#!/usr/bin/env bash
# Abre uma issue quando a pelúcia ou os stickers do Claude Code voltam ao estoque.
# Esgotado: o formulário redireciona para /sorry. Nunca preenche nem envia nada.
set -euo pipefail
BASE="${AVISO_BASE:-https://app.brilliantmade.com/r}"
PAUSA="${AVISO_PAUSA:-45}"
DONO="${GITHUB_REPOSITORY_OWNER:?}"

aberta() { gh issue list --state open --label "$1" --json number --jq '.[0].number // empty'; }

avisar() { # etiqueta, título, texto. Uma issue por vez, para não repetir o aviso.
  local n; n=$(aberta "$1")
  if [ -n "$n" ]; then echo "Já avisado na issue $n"; return; fi
  gh label create "$1" --force >/dev/null
  gh issue create --title "$2" --label "$1" --body "@$DONO $3"
}

encerrar() { # etiqueta, comentário
  local n; n=$(aberta "$1")
  if [ -n "$n" ]; then gh issue close "$n" --comment "$2"; fi
}

estado() {
  local url="$BASE/$1" saida codigo final
  saida=$(curl -sSL -m 30 -o /dev/null -w '%{http_code} %{url_effective}' "$url" 2>/dev/null) || true
  codigo="${saida%% *}"; final="${saida#* }"; final="${final%%\?*}"; final="${final%/}"
  if [ "$codigo" = 200 ] && [ "$final" = "$url/sorry" ]; then echo esgotado
  elif [ "$codigo" = 200 ] && { [ "$final" = "$url" ] || [[ "$final" == "$url"/* ]]; }; then echo disponivel
  else echo "indefinido (HTTP $codigo)"; fi
}

checar() {
  local slug="$1" nome="$2" e i
  for i in 1 2 3; do
    e=$(estado "$slug")
    case "$e" in indefinido*) if [ "$i" -lt 3 ]; then sleep "$PAUSA"; fi ;; *) break ;; esac
  done
  echo "$(date -u '+%F %T') UTC | $nome: $e"
  case "$e" in
    disponivel)
      encerrar "falha-$slug" "A checagem voltou a funcionar."
      avisar "estoque-$slug" "$nome: voltou ao estoque!" "O formulário parece aberto. Peça logo: $BASE/$slug" ;;
    esgotado)
      encerrar "falha-$slug" "A checagem voltou a funcionar."
      encerrar "estoque-$slug" "Esgotou de novo." ;;
    *) avisar "falha-$slug" "Problema ao verificar: $nome" "Três tentativas falharam: $e. A página pode ter mudado." ;;
  esac
}

if [ "${TESTAR_AVISO:-}" = true ]; then
  avisar teste "Teste do aviso" "Se isto apareceu no iPhone, o aviso funciona. Pode fechar esta issue."
fi
checar claude-code-plushies "Pelúcia Clawd"
checar claude-code-stickers "Stickers do Claude Code"
