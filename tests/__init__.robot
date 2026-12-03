*** Settings ***
Documentation     Testes automatizados da impressora Perto (PertoPrinter).
...               Tag simulado: só sem impressora. Tag equipamento: só na impressora.
...               Sem tag: roda nos dois modos.

Resource          ../resources/flows/sessao.resource

Suite Setup       Conectar à impressora configurada
Suite Teardown    Encerrar a sessão de impressão
