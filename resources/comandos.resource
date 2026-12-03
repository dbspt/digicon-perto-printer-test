*** Settings ***
Documentation    Comandos ESC/POS da PertoPrinter com nomes legíveis.
...              Os bytes ficam só neste arquivo, como os localizadores ficam só nas páginas.
...              Fonte: Manual de Comandos PertoPrinter, código 269.32.333, revisão 06.

Library          ../libraries/ImpressoraPerto.py
Resource         ../config/ambiente.resource


*** Variables ***
${INICIALIZAR}                   1B 40
${NEGRITO_LIGADO}                1B 45 01
${NEGRITO_DESLIGADO}             1B 45 00
${INVERTIDO_LIGADO}              1D 42 01
${INVERTIDO_DESLIGADO}           1D 42 00
${ALINHAR_A_ESQUERDA}            1B 61 00
${ALINHAR_AO_CENTRO}             1B 61 01
${LETRA_GRANDE}                  1B 21 30
${LETRA_NORMAL}                  1B 21 00
${TABELA_850}                    1B 74 02
${QUEBRA_DE_LINHA}               0D 0A
${AVANCAR_QUATRO_LINHAS}         1B 64 04
${CORTAR_O_PAPEL}                1D 56 42 00
${PULSO_DA_GAVETA}               1B 70 00 19 FA
${INICIO_DO_QR_CODE}             1D 28 6B
${INICIO_DO_CODIGO_DE_BARRAS}    1D 6B 45


*** Keywords ***
Inicializar a impressora
    [Documentation]    ESC @: volta fonte, alinhamento e modos ao padrão.
    Enviar comando    ${INICIALIZAR}

Ligar o negrito
    [Documentation]    ESC E 1: as próximas letras saem enfatizadas.
    Enviar comando    ${NEGRITO_LIGADO}

Desligar o negrito
    [Documentation]    ESC E 0: volta à letra normal.
    Enviar comando    ${NEGRITO_DESLIGADO}

Ligar a impressão invertida
    [Documentation]    GS B 1: letra branca em fundo preto.
    Enviar comando    ${INVERTIDO_LIGADO}

Desligar a impressão invertida
    [Documentation]    GS B 0: volta à letra preta em fundo branco.
    Enviar comando    ${INVERTIDO_DESLIGADO}

Alinhar à esquerda
    [Documentation]    ESC a 0.
    Enviar comando    ${ALINHAR_A_ESQUERDA}

Alinhar ao centro
    [Documentation]    ESC a 1.
    Enviar comando    ${ALINHAR_AO_CENTRO}

Usar letra grande
    [Documentation]    ESC ! com largura e altura duplas.
    Enviar comando    ${LETRA_GRANDE}

Usar letra normal
    [Documentation]    ESC ! 0: largura e altura normais.
    Enviar comando    ${LETRA_NORMAL}

Selecionar a tabela de caracteres 850
    [Documentation]    ESC t 2: tabela 850, que aceita os acentos do português.
    Enviar comando    ${TABELA_850}

Imprimir linha
    [Documentation]    Envia o texto e a quebra de linha, que manda imprimir o buffer.
    [Arguments]    ${texto}
    Enviar texto    ${texto}
    Enviar comando    ${QUEBRA_DE_LINHA}

Avançar e cortar o papel
    [Documentation]    ESC d 4 e GS V: avança quatro linhas para não cortar o texto e corta.
    Enviar comando    ${AVANCAR_QUATRO_LINHAS}
    Enviar comando    ${CORTAR_O_PAPEL}

Abrir a gaveta
    [Documentation]    ESC p: pulso de 50 ms no conector da gaveta, se houver uma ligada.
    Enviar comando    ${PULSO_DA_GAVETA}
