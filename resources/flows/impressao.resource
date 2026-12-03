*** Settings ***
Documentation    Impressões de negócio e as verificações do que foi enviado e confirmado.

Resource         ../comandos.resource


*** Variables ***
${ID_DA_TAREFA}    0001


*** Keywords ***
Imprimir cupom de teste
    [Documentation]    Uma linha em negrito, seguida de avanço e corte.
    [Arguments]    ${texto}
    Inicializar a impressora
    Ligar o negrito
    Imprimir linha    ${texto}
    Desligar o negrito
    Avançar e cortar o papel

Imprimir texto acentuado
    [Documentation]    Seleciona a tabela 850 antes do texto, para os acentos saírem certos.
    [Arguments]    ${texto}
    Inicializar a impressora
    Selecionar a tabela de caracteres 850
    Imprimir linha    ${texto}

Imprimir cupom de demonstração
    [Documentation]    Cupom completo para fotografar: título, faixa invertida, QR Code, barras e corte.
    Inicializar a impressora
    Selecionar a tabela de caracteres 850
    Alinhar ao centro
    Imprimir cabeçalho da demonstração
    Imprimir QR Code    https://www.perto.com.br
    Imprimir código de barras    DIGICON
    Alinhar à esquerda
    Avançar e cortar o papel

Imprimir cabeçalho da demonstração
    [Documentation]    Título em letra grande, subtítulo e a faixa invertida da Academy.
    Usar letra grande
    Imprimir linha    PertoPrinter
    Usar letra normal
    Imprimir linha    Teste automatizado com Robot Framework
    Ligar a impressão invertida
    Imprimir linha    ${SPACE}QUALITY AND AUTOMATION ACADEMY${SPACE}
    Desligar a impressão invertida

O código de barras deve recusar
    [Documentation]    CODE39 só aceita números, letras maiúsculas, espaço e $ % + - . /
    [Arguments]    ${conteudo}
    Run Keyword And Expect Error    *CODE39 não aceita*    Imprimir código de barras    ${conteudo}

A impressora deve confirmar a tarefa
    [Documentation]    GS ( H: a impressora avisa quando termina o último comando recebido.
    ${confirmada}=    Pedir confirmação da tarefa    ${ID_DA_TAREFA}
    Should Be Equal    ${confirmada}    ${ID_DA_TAREFA}
    ...    msg=A impressora não confirmou o fim da tarefa ${ID_DA_TAREFA}.

A inicialização deve ter sido enviada
    [Documentation]    ESC @ está entre os bytes enviados.
    Os bytes enviados devem conter    ${INICIALIZAR}

O corte deve ter sido enviado
    [Documentation]    GS V está entre os bytes enviados.
    Os bytes enviados devem conter    ${CORTAR_O_PAPEL}

O pulso da gaveta deve ter sido enviado
    [Documentation]    ESC p está entre os bytes enviados.
    Os bytes enviados devem conter    ${PULSO_DA_GAVETA}

O texto deve ter sido enviado
    [Documentation]    O texto, convertido para a tabela 850, está entre os bytes enviados.
    [Arguments]    ${texto}
    ${texto_em_bytes}=    Converter texto para bytes    ${texto}
    Os bytes enviados devem conter    ${texto_em_bytes}

O texto deve ter sido enviado na tabela 850
    [Documentation]    A tabela 850 foi selecionada e o texto foi enviado nela.
    [Arguments]    ${texto}
    Os bytes enviados devem conter    ${TABELA_850}
    O texto deve ter sido enviado    ${texto}

O QR Code deve ter sido enviado
    [Documentation]    O comando GS ( k e o conteúdo do QR Code estão entre os bytes enviados.
    [Arguments]    ${conteudo}
    Os bytes enviados devem conter    ${INICIO_DO_QR_CODE}
    O texto deve ter sido enviado    ${conteudo}

O código de barras deve ter sido enviado
    [Documentation]    O comando GS k CODE39 e o conteúdo estão entre os bytes enviados.
    [Arguments]    ${conteudo}
    Os bytes enviados devem conter    ${INICIO_DO_CODIGO_DE_BARRAS}
    O texto deve ter sido enviado    ${conteudo}

Nenhum byte deve ter sido enviado
    [Documentation]    O registro de bytes enviados está vazio.
    ${enviados}=    Bytes enviados
    Should Be Empty    ${enviados}    msg=Bytes foram enviados quando não deveriam: ${enviados}

Os bytes enviados devem conter
    [Documentation]    Compara o registro de bytes enviados com o trecho esperado, em hexadecimal.
    [Arguments]    ${trecho}
    ${enviados}=    Bytes enviados
    Should Contain    ${enviados}    ${trecho}    msg=Os bytes ${trecho} não foram enviados.
