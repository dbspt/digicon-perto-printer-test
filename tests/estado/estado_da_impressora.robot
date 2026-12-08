*** Settings ***
Documentation    Estado que a impressora informa em tempo real (DLE EOT).

Resource         ../../resources/flows/estado.resource


*** Test Cases ***
Impressora pronta para imprimir
    [Documentation]    Papel presente, tampa fechada e nenhum erro antes de imprimir.
    A impressora deve estar com papel
    A tampa deve estar fechada
    A impressora não deve indicar erro

Falta de papel é detectada
    [Documentation]    Sem bobina, o estado do papel indica a falta.
    [Tags]    simulado
    Simular condição    sem papel
    A impressora deve indicar falta de papel
    [Teardown]    Voltar à condição normal

Pouco papel avisa sem impedir a impressão
    [Documentation]    Com a bobina no fim, a impressora avisa, mas ainda tem papel.
    [Tags]    simulado
    Simular condição    pouco papel
    A impressora deve indicar pouco papel
    A impressora deve estar com papel
    [Teardown]    Voltar à condição normal

Tampa aberta é detectada
    [Documentation]    Com a tampa aberta, o estado offline indica a tampa.
    [Tags]    simulado
    Simular condição    tampa aberta
    A impressora deve indicar tampa aberta
    [Teardown]    Voltar à condição normal

Erro de corte é detectado
    [Documentation]    Com a guilhotina travada, o estado de erro indica o corte.
    [Tags]    simulado
    Simular condição    erro de corte
    A impressora deve indicar erro de corte
    [Teardown]    Voltar à condição normal
