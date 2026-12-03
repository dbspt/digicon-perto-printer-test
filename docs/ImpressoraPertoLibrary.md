# ImpressoraPerto: biblioteca Robot Framework para a PertoPrinter

`libraries/ImpressoraPerto.py` é a biblioteca Python que dá ao Robot Framework as keywords para conversar com a impressora térmica **PertoPrinter**. Ela envia comandos ESC/POS, lê o estado da impressora e guarda tudo o que foi enviado.

Ela funciona em dois modos:

| Modo | Para que serve | Precisa de impressora? |
|---|---|---|
| `serial` | Conversa com a impressora real pela porta COM (USB-serial FTDI). | Sim |
| `simulado` | Um simulador em memória responde como a impressora. | Não |

> **Regra de projeto:** a biblioteca só **age** (envia bytes) e **traduz** (bytes em palavras, como `sem_papel: True`). Quem decide se o teste passou é o Robot, nas keywords de verificação dos resources (`Should Be True`, `Should Contain`, ...). Por isso nenhuma keyword desta biblioteca afirma resultado de negócio.

---

## Sumário

1. [Requisitos e instalação](#1-requisitos-e-instalação)
2. [Importação no Robot](#2-importação-no-robot)
3. [Ciclo de uso](#3-ciclo-de-uso)
4. [Referência das keywords](#4-referência-das-keywords)
5. [Estado da impressora (DLE EOT)](#5-estado-da-impressora-dle-eot)
6. [Confirmação de tarefa (GS ( H)](#6-confirmação-de-tarefa-gs--h)
7. [Registro de bytes enviados](#7-registro-de-bytes-enviados)
8. [O simulador](#8-o-simulador)
9. [Erros e mensagens](#9-erros-e-mensagens)
10. [Boas práticas de uso](#10-boas-práticas-de-uso)
11. [Como a biblioteca é construída](#11-como-a-biblioteca-é-construída)
12. [Referências](#12-referências)

---

## 1. Requisitos e instalação

| Item | Versão usada no projeto |
|---|---|
| Python | 3.10 ou mais novo (testado com 3.13) |
| robotframework | 7.4.2 |
| pyserial | 3.5 |

```powershell
pip install -r requirements.txt
```

Para usar o modo `serial`:

- a impressora ligada, com bobina e com a tampa fechada;
- o cabo USB conectado: o Windows cria uma porta **COM** (Gerenciador de Dispositivos > Portas (COM e LPT) > *USB Serial Port (COMx)*);
- parâmetros da serial: **115200 bps** (ou 9600), **8N1** (8 bits de dados, sem paridade, 1 bit de parada).

---

## 2. Importação no Robot

A biblioteca é importada por caminho, a partir do arquivo que a usa:

```robotframework
*** Settings ***
Library    ../libraries/ImpressoraPerto.py
```

No projeto, só `resources/comandos.resource` importa a biblioteca. Os outros resources importam `comandos.resource`, e os testes importam os resources de `flows/`.

| Característica | Valor | O que significa na prática |
|---|---|---|
| Escopo | `GLOBAL` | Existe **uma única instância** em toda a execução. A conexão aberta no `tests/__init__.robot` continua valendo em todas as suites. |
| Keywords automáticas | desligadas (`auto_keywords=False`) | Só os métodos marcados com `@keyword` viram keywords. Métodos internos (`_enviar`, `_ler_ate`, ...) ficam invisíveis para o Robot. |
| Argumentos na importação | nenhum | Conexão, porta e velocidade são passadas para `Conectar à impressora`. |

---

## 3. Ciclo de uso

```robotframework
*** Settings ***
Library           ../libraries/ImpressoraPerto.py
Suite Setup       Conectar à impressora    serial    COM5    115200
Suite Teardown    Desconectar da impressora

*** Test Cases ***
Imprimir uma linha em negrito
    Limpar bytes enviados
    Enviar comando    1B 40          # ESC @: inicializa
    Enviar comando    1B 45 01       # ESC E 1: negrito
    Enviar texto      Olá, Perto!
    Enviar comando    0D 0A          # CR LF: imprime a linha
    ${id}=    Pedir confirmação da tarefa    0001
    Should Be Equal    ${id}    0001
```

No projeto, os bytes **não** aparecem nos testes: eles ficam com nome em `resources/comandos.resource` (`Inicializar a impressora`, `Ligar o negrito`, `Imprimir linha`...). O exemplo acima só mostra as keywords da biblioteca em ação.

---

## 4. Referência das keywords

Resumo:

| Grupo | Keyword | Devolve |
|---|---|---|
| Conexão | [Listar portas seriais](#listar-portas-seriais) | lista de texto |
| Conexão | [Conectar à impressora](#conectar-à-impressora) | descrição da conexão |
| Conexão | [Desconectar da impressora](#desconectar-da-impressora) | nada |
| Envio | [Enviar comando](#enviar-comando) | nada |
| Envio | [Enviar texto](#enviar-texto) | nada |
| Envio | [Imprimir QR Code](#imprimir-qr-code) | nada |
| Envio | [Imprimir código de barras](#imprimir-código-de-barras) | nada |
| Leitura | [Ler estado](#ler-estado) | dicionário |
| Leitura | [Pedir confirmação da tarefa](#pedir-confirmação-da-tarefa) | identificador ou vazio |
| Registro | [Bytes enviados](#bytes-enviados) | texto hexadecimal |
| Registro | [Limpar bytes enviados](#limpar-bytes-enviados) | nada |
| Registro | [Converter texto para bytes](#converter-texto-para-bytes) | texto hexadecimal |
| Simulador | [Simular condição](#simular-condição) | nada |

Os nomes das keywords têm acento e o Robot ignora maiúsculas, espaços e `_` ao procurar uma keyword. Mesmo assim, escreva sempre como na tabela: é assim que o Robocop do projeto confere.

### Listar portas seriais

Lista as portas COM que o sistema enxerga. Serve para descobrir em qual porta a impressora está.

| Argumento | — |
|---|---|
| **Devolve** | Lista com um texto por porta, no formato `PORTA \| descrição \| identificação do hardware`. |

```robotframework
${portas}=    Listar portas seriais
Log    ${portas}
# ['COM5 | USB Serial Port (COM5) | USB VID:PID=0403:6001 SER=...']
```

Funciona sem conexão aberta.

### Conectar à impressora

Abre a conexão. No modo `serial`, confirma que a impressora responde antes de devolver.

| Argumento | Padrão | Descrição |
|---|---|---|
| `conexao` | `simulado` | `simulado` ou `serial`. |
| `porta` | vazio | Porta COM, por exemplo `COM5`. Vazio: a porta é descoberta sozinha (veja abaixo). |
| `baud` | `115200` | Velocidade em bps. Vazio: tenta `115200` e depois `9600`. |

**Devolve:** um texto que descreve a conexão: `simulador em memória` ou `COM5 a 115200 bps`. O projeto grava esse texto no relatório com `Set Suite Metadata`.

Como funciona, passo a passo:

1. Fecha uma conexão anterior, se houver, e limpa o [registro de bytes enviados](#7-registro-de-bytes-enviados).
2. `simulado`: cria o simulador e termina aqui.
3. `serial` com `porta` vazia: procura **uma única** porta cuja descrição, fabricante ou identificação contenha `perto`, `ftdi` ou `usb serial`. Se não encontrar nenhuma, ou se encontrar mais de uma, falha e lista as portas disponíveis.
4. Abre a porta com 8N1, `timeout` de leitura 0,2 s e `write_timeout` de 2 s.
5. Envia `DLE EOT 1` (`10 04 01`) e espera um byte de estado válido por até 1 s. Se não vier, fecha e tenta a próxima velocidade.
6. Se nenhuma velocidade responder, falha com a mensagem *"A impressora em COM5 não respondeu em [115200] bps. Confira se está ligada, com papel e com a tampa fechada."*

```robotframework
${conexao}=    Conectar à impressora    simulado
${conexao}=    Conectar à impressora    serial                  # porta e velocidade automáticas
${conexao}=    Conectar à impressora    serial    COM5    115200
${conexao}=    Conectar à impressora    serial    COM5    ${EMPTY}   # tenta 115200 e 9600
```

### Desconectar da impressora

Fecha a conexão. Pode ser chamada mais de uma vez e também sem conexão aberta: não gera erro.

```robotframework
Suite Teardown    Desconectar da impressora
```

### Enviar comando

Envia bytes escritos em **hexadecimal**, separados por espaço. É a keyword usada para qualquer comando ESC/POS.

| Argumento | Descrição |
|---|---|
| `bytes_hex` | Bytes em hexadecimal, por exemplo `1B 40` ou `1D 56 42 00`. Maiúsculas e minúsculas são aceitas. |

```robotframework
Enviar comando    1B 40           # ESC @    inicializa
Enviar comando    1B 61 01        # ESC a 1  centraliza
Enviar comando    1D 56 42 00     # GS V     avança e corta
```

Falha com `ValueError` se o texto tiver algo que não seja hexadecimal (`non-hexadecimal number found in fromhex()`).

### Enviar texto

Envia texto para o buffer de impressão, codificado na **tabela de caracteres 850** (`cp850`), que tem os acentos do português.

| Argumento | Descrição |
|---|---|
| `texto` | O texto a imprimir. |

- O texto **não sai sozinho**: ele fica no buffer até chegar uma quebra de linha (`0D 0A`) ou um comando de impressão. No projeto, `Imprimir linha` envia o texto e a quebra juntos.
- Para os acentos saírem certos, a impressora também precisa estar na tabela 850: envie `ESC t 2` (`1B 74 02`) antes. No projeto, isso é `Selecionar a tabela de caracteres 850`.
- Caracteres que não existem na tabela 850 (emoji, por exemplo) fazem a keyword falhar com `UnicodeEncodeError`.

```robotframework
Enviar comando    1B 74 02
Enviar texto      Impressão térmica: ação concluída
Enviar comando    0D 0A
```

### Imprimir QR Code

Desenha um QR Code centralizado, usando a sequência `GS ( k` do manual.

| Argumento | Padrão | Descrição |
|---|---|---|
| `conteudo` | — | Texto do QR Code (codificado em UTF-8). |
| `tamanho` | `6` | Tamanho do módulo (cada "quadradinho"), de 1 a 16. Valores fora da faixa são ajustados para o limite mais próximo. |

Bytes enviados, em ordem:

| Bytes | Função |
|---|---|
| `1B 61 01` | Centraliza. |
| `1D 28 6B 04 00 31 41 32 00` | Modelo 2. |
| `1D 28 6B 03 00 31 43 nn` | Tamanho do módulo. |
| `1D 28 6B 03 00 31 45 31` | Correção de erro nível M. |
| `1D 28 6B pL pH 31 50 30 <dados>` | Guarda os dados. |
| `1D 28 6B 03 00 31 51 30` | Imprime o símbolo. |
| `0D 0A` | Quebra de linha. |

> O alinhamento **continua centralizado** depois da keyword. Use `ESC a 0` (`Alinhar à esquerda`) se o que vem depois precisa sair à esquerda.

```robotframework
Imprimir QR Code    https://www.perto.com.br
Imprimir QR Code    https://www.perto.com.br    tamanho=8
```

### Imprimir código de barras

Imprime um **CODE39** centralizado, com o texto legível abaixo das barras.

| Argumento | Descrição |
|---|---|
| `conteudo` | Texto do código. Espaços nas pontas são removidos e as letras são convertidas para maiúsculas. |

O CODE39 só aceita `0-9`, `A-Z`, espaço e `$ % + - . /`. Qualquer outro caractere, ou conteúdo vazio, faz a keyword falhar **antes** de enviar qualquer byte, com uma mensagem como `CODE39 não aceita os caracteres ['@', 'Ã', 'Ç'].` (para `ação@digicon`) ou `CODE39 não aceita os caracteres vazio.`.

Bytes enviados: `1B 61 01` (centraliza), `1D 48 02` (texto abaixo), `1D 68 50` (altura 80 pontos), `1D 77 03` (largura do módulo 3), `1D 6B 45 nn <texto>` (CODE39 com `nn` caracteres) e `0D 0A`.

```robotframework
Imprimir código de barras    DIGICON
Run Keyword And Expect Error    *CODE39 não aceita*    Imprimir código de barras    ação@digicon
```

Assim como no QR Code, o alinhamento continua centralizado.

### Ler estado

Pergunta à impressora um dos quatro estados em tempo real (`DLE EOT n`) e devolve **cada bit com nome**.

| Argumento | Descrição |
|---|---|
| `tipo` | `impressora`, `offline`, `erro` ou `papel`. |

**Devolve:** um dicionário com um valor `True`/`False` para cada bit conhecido, mais a chave `byte` com o valor recebido (por exemplo `'0x12'`). As chaves de cada tipo estão na [seção 5](#5-estado-da-impressora-dle-eot).

```robotframework
${papel}=    Ler estado    papel
Should Not Be True    ${papel}[sem_papel]      msg=Sem papel: coloque a bobina.
Should Not Be True    ${papel}[pouco_papel]    msg=A bobina está acabando.
Log    Byte recebido: ${papel}[byte]
```

- O valor também aparece no log: `Estado papel: {'pouco_papel': False, 'sem_papel': False, 'byte': '0x12'}`.
- A pergunta **não** entra no registro de bytes enviados: ela é leitura, não impressão.
- Espera até 1 s pela resposta. Sem resposta, ou com resposta fora do formato do manual, falha com `Resposta de estado inválida para DLE EOT 4: nenhuma.`
- Tipo desconhecido falha com `ValueError`.

### Pedir confirmação da tarefa

Pede à impressora que **avise quando terminar** tudo o que recebeu até aqui (`GS ( H`, *Process ID*). É a forma de saber que a impressão foi processada, e não só enviada.

| Argumento | Padrão | Descrição |
|---|---|---|
| `identificador` | `0001` | Exatamente 4 caracteres ASCII. A impressora devolve o mesmo identificador. |
| `espera` | `5` | Segundos de espera pela resposta. |

**Devolve:** o identificador confirmado (por exemplo `0001`), ou **texto vazio** se a resposta não chegar no tempo. A keyword **não falha** por falta de resposta: quem decide é o teste.

```robotframework
${confirmada}=    Pedir confirmação da tarefa    0001
Should Be Equal    ${confirmada}    0001    msg=A impressora não confirmou o fim da tarefa.
```

Detalhes na [seção 6](#6-confirmação-de-tarefa-gs--h).

### Bytes enviados

Devolve tudo o que foi enviado desde a conexão ou desde a última limpeza, em hexadecimal maiúsculo, com os bytes separados por espaço.

```robotframework
${enviados}=    Bytes enviados
Should Contain    ${enviados}    1D 56 42 00    msg=O corte não foi enviado.
```

### Limpar bytes enviados

Esvazia o registro. Use no início de cada teste (no projeto, `Test Setup    Limpar bytes enviados`), para cada teste olhar só para os próprios bytes.

### Converter texto para bytes

Devolve, em hexadecimal, os bytes que `Enviar texto` enviaria para um texto. Serve para procurar um texto dentro de `Bytes enviados`.

```robotframework
${esperado}=    Converter texto para bytes    ação
# '61 87 C6 6F'
${enviados}=    Bytes enviados
Should Contain    ${enviados}    ${esperado}
```

> Usa a tabela 850, como `Enviar texto`. O QR Code usa UTF-8: para conteúdo **só com caracteres ASCII** (URLs, por exemplo) as duas codificações dão os mesmos bytes; com acentos, não.

### Simular condição

Muda a resposta do simulador para uma condição de falha ou de aviso. **Só funciona no modo `simulado`**: no modo `serial`, falha com *"Simular condição só funciona com a conexão simulado."*

| Argumento | Valores aceitos |
|---|---|
| `condicao` | `normal`, `pouco papel`, `sem papel`, `tampa aberta`, `erro de corte` |

```robotframework
Falta de papel é detectada
    [Tags]    simulado
    Simular condição    sem papel
    A impressora deve indicar falta de papel
    [Teardown]    Simular condição    normal
```

A condição continua valendo até ser trocada. Sempre volte para `normal` no `[Teardown]`, para o próximo teste não herdar a falha.

---

## 5. Estado da impressora (DLE EOT)

`Ler estado` envia `10 04 n` e lê **um byte** de resposta. Pelo manual (página 7), uma resposta válida tem sempre os bits 1 e 4 ligados e os bits 0 e 7 desligados, ou seja, `byte & 0x93 == 0x12`. Por isso `0x12` significa "nada ligado".

| `tipo` | `n` | Bytes | Chaves devolvidas | Máscara | Significado |
|---|---|---|---|---|---|
| `impressora` | 1 | `10 04 01` | `gaveta_fechada` | `0x04` | Sinal do sensor da gaveta. |
| | | | `erro_ou_aviso` | `0x08` | Há algum erro ou aviso. |
| `offline` | 2 | `10 04 02` | `tampa_aberta` | `0x04` | Tampa aberta. |
| | | | `avanco_pressionado` | `0x08` | Botão de avanço pressionado. |
| | | | `sem_papel` | `0x20` | Parada por falta de papel. |
| | | | `erro_ou_aviso` | `0x40` | Há algum erro ou aviso. |
| `erro` | 3 | `10 04 03` | `erro_de_corte` | `0x08` | Falha na guilhotina. |
| | | | `algum_erro` | `0x20` | Erro irrecuperável. |
| | | | `algum_aviso` | `0x40` | Aviso (por exemplo, pouco papel). |
| `papel` | 4 | `10 04 04` | `pouco_papel` | `0x0C` | Bobina perto do fim (bits 2 e 3). |
| | | | `sem_papel` | `0x60` | Sem papel (bits 5 e 6). |

Exemplo de leitura: `Ler estado    papel` com resposta `0x1E` (`0001 1110`) devolve `{'pouco_papel': True, 'sem_papel': False, 'byte': '0x1E'}`.

---

## 6. Confirmação de tarefa (GS ( H)

A impressora recebe bytes muito mais rápido do que imprime. Por isso, "enviar" não quer dizer "imprimiu". O comando `GS ( H` resolve isso: a impressora responde só quando termina de processar tudo o que veio antes dele.

| Direção | Bytes | Conteúdo |
|---|---|---|
| Pedido | `1D 28 48 06 00 30 30 i1 i2 i3 i4` | `i1..i4` = identificador (ex.: `30 30 30 31` para `0001`). |
| Resposta | `37 22 i1 i2 i3 i4 00` | O mesmo identificador, entre `37 22` e `00`. |

A keyword limpa o buffer de entrada antes de pedir, espera até 7 bytes por no máximo `espera` segundos e confere o formato. O pedido **entra** no registro de bytes enviados.

Esse é o principal oráculo dos testes de impressão: "a impressora confirmou o fim da tarefa `0001`". Funcionamento conferido na PertoPrinter do laboratório (COM5, 115200 bps).

---

## 7. Registro de bytes enviados

Tudo o que passa por `Enviar comando`, `Enviar texto`, `Imprimir QR Code`, `Imprimir código de barras` e `Pedir confirmação da tarefa` é guardado, **nos dois modos**. Isso permite verificar o que foi mandado mesmo sem impressora:

```robotframework
Cupom de texto é impresso e cortado
    Limpar bytes enviados
    Imprimir cupom de teste    ACADEMY DIGICON
    O texto deve ter sido enviado    ACADEMY DIGICON    # Converter texto para bytes + Should Contain
    O corte deve ter sido enviado                       # Should Contain    1D 56 42 00
    A impressora deve confirmar a tarefa                # Pedir confirmação + Should Be Equal
```

| Entra no registro | Não entra |
|---|---|
| Comandos, textos, QR Code, código de barras, pedido de confirmação | Perguntas de estado (`Ler estado`) e a validação feita por `Conectar à impressora` |

O registro é zerado por `Conectar à impressora` e `Limpar bytes enviados`.

---

## 8. O simulador

No modo `simulado`, a porta serial é trocada por um objeto em memória (`ImpressoraSimulada`) que:

- aceita qualquer byte enviado (nada é impresso);
- responde a `DLE EOT 1` a `4` com o byte da condição atual;
- responde a `GS ( H` com `37 22 <identificador> 00`, como a impressora real.

Bytes de estado de cada condição:

| Condição | `impressora` (n=1) | `offline` (n=2) | `erro` (n=3) | `papel` (n=4) | O que muda |
|---|---|---|---|---|---|
| `normal` | `0x16` | `0x12` | `0x12` | `0x12` | Gaveta fechada, nada mais. |
| `pouco papel` | `0x16` | `0x12` | `0x12` | `0x1E` | `pouco_papel` ligado. |
| `sem papel` | `0x1E` | `0x72` | `0x12` | `0x7E` | `sem_papel`, `erro_ou_aviso` e `pouco_papel` ligados. |
| `tampa aberta` | `0x1E` | `0x56` | `0x12` | `0x12` | `tampa_aberta` e `erro_ou_aviso`. |
| `erro de corte` | `0x1E` | `0x52` | `0x3A` | `0x12` | `erro_de_corte` e `algum_erro`. |

**O que o simulador não faz:** não imprime, não verifica se o comando ESC/POS está certo e não reproduz tempos reais. Ele serve para testar **o lado do teste** (o fluxo, as verificações e as mensagens de falha) e para provocar falhas difíceis de reproduzir na mão. O cupom de verdade só é conferido no modo `serial`.

Para separar os testes, o projeto usa tags:

| Tag | Roda com | Exemplo |
|---|---|---|
| `simulado` | `config/simulado.args` | Falta de papel, tampa aberta e erro de corte provocados por `Simular condição`. |
| `equipamento` | `config/equipamento.args` | Cupom de demonstração para fotografar. |
| sem tag | os dois | Cupom de texto, acentos, QR Code, código de barras, gaveta. |

---

## 9. Erros e mensagens

| Situação | Tipo | Mensagem |
|---|---|---|
| Keyword usada sem conexão | `AssertionError` | `A impressora não está conectada: use Conectar à impressora.` |
| `conexao` inválida | `ValueError` | `Conexão 'usb' desconhecida: use simulado ou serial.` |
| Porta não encontrada ou ambígua | `AssertionError` | `Não foi possível escolher a porta da impressora. Informe PORTA. Portas: ...` |
| Porta ocupada ou inexistente | `SerialException` (pyserial) | `could not open port 'COM5': PermissionError(...)`. Feche outro programa que use a porta. |
| Impressora não responde | `AssertionError` | `A impressora em COM5 não respondeu em [115200] bps. Confira se está ligada, com papel e com a tampa fechada.` |
| Estado inválido ou sem resposta | `AssertionError` | `Resposta de estado inválida para DLE EOT 2: nenhuma.` |
| `tipo` de estado inválido | `ValueError` | `Tipo de estado 'bobina' desconhecido: use ['impressora', 'offline', 'erro', 'papel'].` |
| Hexadecimal inválido | `ValueError` | `non-hexadecimal number found in fromhex() arg at position ...` |
| Texto fora da tabela 850 | `UnicodeEncodeError` | `'charmap' codec can't encode character ...` |
| CODE39 com caractere inválido | `ValueError` | `CODE39 não aceita os caracteres ['@', 'Ã', 'Ç'].` |
| Identificador da tarefa sem 4 caracteres | `ValueError` | `O identificador da tarefa precisa ter 4 caracteres.` |
| `Simular condição` no modo serial | `AssertionError` | `Simular condição só funciona com a conexão simulado.` |
| Condição simulada inválida | `ValueError` | `Condição 'xyz' desconhecida: use ['normal', 'pouco papel', ...].` |

Diagnóstico rápido para o modo `serial`:

1. `Listar portas seriais`: a porta aparece?
2. A impressora está ligada, com a tampa fechada e a luz de erro apagada?
3. Outro programa (monitor serial, script Python) está com a porta aberta?
4. Tente `-v BAUD:${EMPTY}` para testar 115200 e 9600.

---

## 10. Boas práticas de uso

- **Nunca use bytes dentro de um teste.** Dê nome aos comandos em `comandos.resource` (`Ligar o negrito`, `Avançar e cortar o papel`) e use esse nome.
- **Verifique no Robot.** A biblioteca devolve dados (`${papel}[sem_papel]`, `${confirmada}`, `${enviados}`). A decisão fica numa keyword de verificação com mensagem clara: `Should Not Be True    ${papel}[sem_papel]    msg=Sem papel: coloque a bobina e rode de novo.`
- **Conecte uma vez.** Com escopo `GLOBAL`, abra a conexão no `Suite Setup` do `tests/__init__.robot` e feche no `Suite Teardown`. Abrir e fechar a porta a cada teste é lento e não testa nada a mais.
- **Limpe o registro em cada teste** (`Test Setup    Limpar bytes enviados`).
- **Termine os testes de impressão com uma confirmação** (`Pedir confirmação da tarefa`): ela é a prova de que a impressora processou o cupom.
- **Volte o simulador ao normal** no `[Teardown]` de quem usou `Simular condição`.
- **Economize papel:** só corte (`GS V`) quando o cupom estiver completo. No projeto, o `Suite Teardown` corta o que sobrou.

---

## 11. Como a biblioteca é construída

O Robot Framework aceita bibliotecas escritas em Python: uma classe (ou um módulo) cujos métodos viram keywords. A `ImpressoraPerto` usa os decoradores da API oficial:

```python
from robot.api.deco import keyword, library

@library(scope="GLOBAL", auto_keywords=False)   # uma instância por execução; só @keyword vira keyword
class ImpressoraPerto:

    @keyword("Ler estado")                      # nome em português, com espaços e acentos
    def ler_estado(self, tipo):                 # os argumentos do método são os argumentos da keyword
        """Pergunta o estado (DLE EOT) e devolve cada bit com nome."""   # vira a documentação da keyword
        ...
        return estado                           # o retorno vai para ${variavel}= no Robot
```

| Conceito | Como aparece na biblioteca |
|---|---|
| Nome da keyword | `@keyword("Conectar à impressora")`. Sem o decorador, o nome viria do método (`conectar` → `Conectar`). |
| Argumentos e valores padrão | Parâmetros do método: `def conectar(self, conexao="simulado", porta="", baud="115200")`. |
| Falha da keyword | Qualquer exceção: `AssertionError` para "o equipamento não respondeu como esperado", `ValueError` para "argumento errado". A mensagem vai para o log. |
| Log | `from robot.api import logger` e `logger.info(...)`. |
| Documentação | Docstring do módulo, da classe e de cada método. |
| Estado entre keywords | Atributos da instância (`self._porta`, `self._enviados`), que vivem enquanto a instância vive: com `GLOBAL`, a execução inteira. |

Para gerar a documentação HTML das keywords direto do código (Libdoc):

```powershell
python -m robot.libdoc libraries/ImpressoraPerto.py docs/ImpressoraPerto.html
```

Para acrescentar uma keyword:

1. Crie um método público com `@keyword("Nome em português")` e uma docstring de uma linha.
2. Faça o método **agir** (enviar bytes) ou **traduzir** (ler e devolver dados). Não coloque `assert` de regra de negócio nele.
3. Use `self._enviar(dados)` para enviar: ele exige conexão e grava no registro.
4. Se o comando tiver resposta, faça o simulador responder também (`ImpressoraSimulada._responder`), para o teste rodar sem hardware.
5. Dê nome aos bytes em `comandos.resource` e escreva a verificação num resource de `flows/`.

---

## 12. Referências

- **Manual de Comandos PertoPrinter**, Perto S.A., código 269.32.333, revisão 06: comandos ESC/POS (`ESC @`, `ESC E`, `GS V`, `GS ( k`, `GS k`...), `DLE EOT` (páginas 3 e 7) e `GS ( H`.
- **Robot Framework User Guide, Creating test libraries**: https://robotframework.org/robotframework/latest/RobotFrameworkUserGuide.html#creating-test-libraries
- **Robot Framework User Guide, Library scope**: https://robotframework.org/robotframework/latest/RobotFrameworkUserGuide.html#library-scope
- **Robot Framework User Guide, Libdoc**: https://robotframework.org/robotframework/latest/RobotFrameworkUserGuide.html#libdoc
- **API `robot.api.deco` (`@library`, `@keyword`)**: https://robot-framework.readthedocs.io/en/stable/autodoc/robot.api.html#module-robot.api.deco
- **pyserial**: https://pyserial.readthedocs.io/
