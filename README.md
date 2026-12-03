# Testes automatizados da impressora Perto

Robot Framework conversando com a PertoPrinter pela porta serial (ESC/POS).
O mesmo conjunto de testes roda **sem impressora** (simulador) ou **na impressora**.

## Preparar (uma vez)

```powershell
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt
```

## Executar

Sem impressora (simulador):

```powershell
robot -A config/simulado.args tests
```

Na impressora (a porta é descoberta sozinha; para forçar, use `-v PORTA:COM5`):

```powershell
robot -A config/equipamento.args tests
```

Um teste só:

```powershell
robot -A config/simulado.args -t "QR Code é impresso" tests
```

Relatórios em `results/simulado/` e `results/equipamento/` (`log.html`, `report.html`, `xunit.xml`).

## Tags

| Tag | Roda em |
|---|---|
| `simulado` | só no simulador (falta de papel, tampa aberta, erro de corte) |
| `equipamento` | só na impressora (cupom de demonstração para fotografar) |
| sem tag | nos dois modos |

## Estrutura

```
config/        ambiente.resource (valores padrão) e os .args de cada modo
libraries/     ImpressoraPerto.py: conversa com a porta serial e traz o simulador
resources/
  comandos.resource      bytes ESC/POS com nomes legíveis (o "page object" da impressora)
  flows/sessao.resource  conectar, inicializar, cortar e desconectar
  flows/impressao.resource  impressões de negócio e verificações dos bytes enviados
  flows/estado.resource     verificações do estado (DLE EOT)
tests/         __init__.robot abre e fecha a conexão; uma pasta por assunto
```

Regra das camadas: **o Python faz a ação, o Robot verifica.**
Os testes só chamam keywords dos `flows`; os bytes ficam só em `comandos.resource`.

## Qualidade do código

```powershell
robocop check tests resources config
robocop format tests resources config
```

A configuração está em `robocop.toml` (nomes de keyword como frase em português).
