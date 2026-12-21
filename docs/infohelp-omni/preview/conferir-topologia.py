"""Read only: consume `compose config --format json` without leaking its env."""
import argparse
import json
from pathlib import Path
import re
import sys

IMAGENS = {
    "app": "ghcr.io/infohelpomni/deskcommcrm@sha256:24aa676c98670da196a2491459e6a3c9a4bf74c43bf164bce5ea01b58599e158",
    "worker": "ghcr.io/infohelpomni/deskcomm-worker@sha256:641ae661804ec79066117bc4e51185c26b06a9f12b95cfeb90dcc506816778d5",
    "scheduler": "ghcr.io/infohelpomni/deskcomm-scheduler@sha256:9cc0228fdb1425333d7372448c993de8fcb4a59eebb0604fdbe9273614bff2e3"
}
WAHA_POR_ARQUITETURA = {
    "amd64": "devlikeapro/waha@sha256:292034dc935fcc63882ebd960d328c35e8776a5610305979290e43c530591134",
    "arm64": "devlikeapro/waha@sha256:033bedbea8bdd72e20f1e56d7f36d7678a60f45a3a33749df262b2c51835bde4"
}
PILHA = {"app", "worker", "scheduler", "caddy", "redis", "srh", "waha"}
REDE_DB = "supabase_private"


def conferir(modelo, projeto, porta, raiz, arquitetura, sem_provedores=False, sem_publicacao=False):
    def exigir(ok, motivo):
        if not ok:
            raise ValueError(motivo)

    exigir(re.fullmatch(r"omni-preview-[a-z0-9][a-z0-9-]*", projeto), "nome de projeto fora do padrão de prévia")
    exigir(1024 <= porta <= 65535, "porta inválida")
    exigir(modelo.get("name") == projeto, "projeto resolvido não é o aprovado")
    redes = modelo["networks"]
    volumes = modelo["volumes"]
    servicos = modelo["services"]
    exigir(PILHA | {"db", "api-gw"} <= servicos.keys(), "faltam serviços da pilha sintética")
    exigir(not modelo.get("configs") and not modelo.get("secrets"), "configs e secrets externos ao contrato da prévia")
    for tipo, recursos in (("rede", redes), ("volume", volumes)):
        for chave, item in recursos.items():
            exigir(item.get("name") == f"{projeto}_{chave}" and not item.get("external"),
                   f"{tipo} não pertence exclusivamente ao projeto")
            exigir(not item.get("driver_opts") and item.get("driver") in (None, "bridge" if tipo == "rede" else "local"),
                   f"driver ou opção de {tipo} fora do contrato")
    exigir(not sem_publicacao or sem_provedores, "modo sem publicação exige isolamento de provedores")
    if sem_provedores:
        exigir(all(item.get("internal") is True for item in redes.values()),
               "perfil sem provedores exige todas as redes internas")
    exigir(REDE_DB in redes, "rede privada de banco ausente")
    for s in ("caddy", "app", "worker", "scheduler", "api-gw", "db"):
        exigir(REDE_DB in servicos[s].get("networks", {}), "serviço necessário fora da rede privada de banco")

    for alias, dono in (("supabase-db", "db"), ("supabase-envoy", "api-gw")):
        for servico, spec in servicos.items():
            redes_servico = spec.get("networks", {})
            ocorrencias = [(rede, nome) for rede, entrada in redes_servico.items()
                           for nome in ((entrada or {}).get("aliases") or []) if nome.casefold() == alias]
            exigir(servico != alias and ocorrencias == ([(REDE_DB, alias)] if servico == dono else []),
                   "alias Supabase ausente, duplicado ou na rede incorreta")

    waha = servicos["waha"]
    exigir(waha.get("image") == WAHA_POR_ARQUITETURA[arquitetura], "digest WAHA não corresponde à arquitetura da prévia")
    exigir(waha.get("environment", {}).get("WHATSAPP_DEFAULT_ENGINE") == "NOWEB", "prévia WAHA não usa NOWEB")

    for s, spec in servicos.items():
        exigir(not spec.get("profiles") and s not in {"voice-agent", "asterisk", "wacalls"},
               "perfil opcional ativo")
        proibidos = ("container_name", "network_mode", "ipc", "pid", "privileged", "devices",
                     "device_cgroup_rules", "volumes_from", "external_links", "extra_hosts", "use_api_socket")
        exigir(not any(spec.get(k) for k in proibidos), "serviço usa identidade/recurso do host")
        portas = spec.get("ports", [])
        if s == "caddy" and not sem_publicacao:
            exigir(len(portas) == 1, "Caddy deve publicar exatamente uma porta")
            p = portas[0]
            exigir(p.get("host_ip") == "127.0.0.1" and str(p.get("published")) == str(porta)
                   and p.get("target") == 8080 and p.get("protocol") == "tcp",
                   "porta do Caddy não é o loopback aprovado")
        else:
            exigir(not portas, "publicação de porta fora do contrato")
        conf_caddy = False
        for m in spec.get("volumes", []):
            tipo, fonte, alvo = (m.get(k) for k in ("type", "source", "target"))
            if tipo == "volume":
                exigir(fonte in volumes, "volume não declarado ou anônimo")
            elif tipo == "bind":
                resolver = Path(fonte).resolve(strict=True)
                conf_caddy = conf_caddy or (s == "caddy" and alvo == "/etc/caddy/Caddyfile"
                             and resolver == raiz / "docs/infohelp-omni/preview/Caddyfile.preview")
                vendor = raiz / ".omni-preview-vendor/docker/volumes"
                exigir(m.get("read_only") and resolver.is_file() and
                       (conf_caddy or (s in {"studio", "api-gw", "db", "supavisor", "functions"}
                                       and resolver.is_relative_to(vendor)))
                       and resolver.name not in {".env", "docker.sock"} and
                       (s != "caddy" or (alvo == "/etc/caddy/Caddyfile" and conf_caddy)),
                       "bind fora do contrato: apenas arquivos locais e somente leitura")
            else:
                raise ValueError("tipo de montagem fora do contrato")
        if s == "caddy":
            exigir(conf_caddy, "Caddyfile de prévia ausente")
        if s in IMAGENS:
            exigir(spec.get("image") == IMAGENS[s], "digest de imagem Omni divergente")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("projeto")
    parser.add_argument("porta", type=int)
    parser.add_argument("checkout", type=Path)
    parser.add_argument("arquitetura", choices=sorted(WAHA_POR_ARQUITETURA))
    parser.add_argument("--sem-provedores", action="store_true")
    parser.add_argument("--sem-publicacao", action="store_true")
    args = parser.parse_args()
    try:
        modelo = json.load(sys.stdin)
        conferir(modelo, args.projeto, args.porta, args.checkout.resolve(strict=True), args.arquitetura, args.sem_provedores, args.sem_publicacao)
    except ValueError as e:
        # Nunca reproduzir o JSON nem valores de variáveis.
        motivo = "JSON inválido" if isinstance(e, json.JSONDecodeError) else str(e)
        print(f"Prévia recusada: {motivo}", file=sys.stderr)
        return 1
    except (OSError, KeyError, AttributeError, TypeError):
        print("Prévia recusada: modelo incompleto ou arquivo ausente", file=sys.stderr)
        return 1
    acesso = "nenhuma porta publicada" if args.sem_publicacao else "uma porta Caddy em loopback"
    print(f"Modelo aprovado: {acesso}, rede e volumes do projeto, digest WAHA aprovado; nada iniciado.")
    if args.sem_provedores:
        print("Redes internas conferidas no modelo; valide entrada e saída no daemon.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
