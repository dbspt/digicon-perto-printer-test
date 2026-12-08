*** Settings ***
Documentation    Impressão de texto.

Resource    ../../resources/flows/impressao.resource

*** Test Cases ***
Imprimir um cupom de texto e cortar
    [Tags]    imprimir
    Imprimir cupom de teste    texto=[ DIGICON ] VAMO DALE
    A inicialização deve ter sido enviada
    O texto deve ter sido enviado    texto=[ DIGICON ] VAMO DALE
    O corte deve ter sido enviado
    A impressora deve confirmar a tarefa
    Imprimir QR Code    conteudo=www.google.com
    Imprimir código de barras    conteudo=GOOGLE