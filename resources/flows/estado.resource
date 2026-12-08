*** Settings ***
Documentation    Verificações do estado da impressora (DLE EOT) e condições do simulador.

Resource         ../comandos.resource


*** Keywords ***
A impressora deve estar com papel
    [Documentation]    Bits 5 e 6 do estado do papel desligados.
    ${papel}=    Ler estado    papel
    Should Not Be True    ${papel}[sem_papel]    msg=Sem papel: coloque a bobina e rode de novo.

A impressora deve indicar falta de papel
    [Documentation]    Bits 5 e 6 do estado do papel ligados.
    ${papel}=          Ler estado    papel
    Should Be True     ${papel}[sem_papel]    msg=A impressora não indicou a falta de papel.

A impressora deve indicar pouco papel
    [Documentation]    Bits 2 e 3 do estado do papel ligados.
    ${papel}=    Ler estado    papel
    Should Be True    ${papel}[pouco_papel]    msg=A impressora não avisou que o papel está acabando.

A tampa deve estar fechada
    [Documentation]    Bit 2 do estado offline desligado.
    ${offline}=    Ler estado    offline
    Should Not Be True    ${offline}[tampa_aberta]    msg=Tampa aberta: feche a tampa da impressora.

A impressora deve indicar tampa aberta
    [Documentation]    Bit 2 do estado offline ligado.
    ${offline}=    Ler estado    offline
    Should Be True    ${offline}[tampa_aberta]    msg=A impressora não indicou a tampa aberta.

A impressora não deve indicar erro
    [Documentation]    Bits de erro e de erro de corte do estado de erro desligados.
    ${erro}=    Ler estado    erro
    Should Not Be True    ${erro}[algum_erro]    msg=A impressora informou um erro.
    Should Not Be True    ${erro}[erro_de_corte]    msg=A impressora informou erro na guilhotina.

A impressora deve indicar erro de corte
    [Documentation]    Bit 3 do estado de erro ligado.
    ${erro}=    Ler estado    erro
    Should Be True    ${erro}[erro_de_corte]    msg=A impressora não indicou o erro de corte.

Voltar à condição normal
    [Documentation]    Desfaz a condição simulada, para o próximo teste começar limpo.
    Simular condição    normal
