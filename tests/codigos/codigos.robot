*** Settings ***
Documentation    QR Code e código de barras gerados pela própria impressora.

Resource         ../../resources/flows/impressao.resource

Test Setup       Limpar bytes enviados


*** Test Cases ***
QR Code é impresso
    [Documentation]    O QR Code com o site da Perto é enviado e a impressora confirma o fim.
    Imprimir QR Code    https://www.perto.com.br
    O QR Code deve ter sido enviado    https://www.perto.com.br
    A impressora deve confirmar a tarefa

Código de barras é impresso
    [Documentation]    O CODE39 é enviado e a impressora confirma o fim.
    Imprimir código de barras    DIGICON
    O código de barras deve ter sido enviado    DIGICON
    A impressora deve confirmar a tarefa

Código de barras recusa caractere inválido
    [Documentation]    Caractere fora do CODE39 é recusado antes de chegar à impressora.
    [Tags]   fail
    O código de barras deve recusar    ação@digicon
    Nenhum byte deve ter sido enviado
