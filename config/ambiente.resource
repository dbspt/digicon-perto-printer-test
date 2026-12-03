*** Settings ***
Documentation    Valores padrão da execução.
...              Para trocar, use os arquivos .args desta pasta ou -v na linha de comando,
...              por exemplo: robot -A config/equipamento.args -v PORTA:COM5 tests


*** Variables ***
${CONEXAO}    simulado
${PORTA}      ${EMPTY}
${BAUD}       115200
