*** Settings ***
Documentation    Abertura e encerramento da conexão com a impressora, usados pela suite principal.

Resource         ../comandos.resource


*** Keywords ***
Conectar à impressora configurada
    [Documentation]    Conecta com CONEXAO, PORTA e BAUD e registra a conexão no relatório.
    ${conexao}=    Conectar à impressora    ${CONEXAO}    ${PORTA}    ${BAUD}
    Set Suite Metadata    Impressora    ${conexao}    top=True
    Inicializar a impressora

Encerrar a sessão de impressão
    [Documentation]    Corta o que ainda estiver no papel e fecha a conexão.
    Avançar e cortar o papel
    Desconectar da impressora
