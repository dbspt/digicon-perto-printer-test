"""Biblioteca da PertoPrinter para o Robot Framework.

Envia comandos ESC/POS e lê as respostas da impressora. Funciona em dois modos:

- ``serial``: fala com a impressora real pela porta COM;
- ``simulado``: um simulador em memória responde como a impressora, sem hardware.

A biblioteca só executa ações e traduz bytes em palavras. Quem decide se o teste
passou é o Robot, nas keywords de verificação dos resources.
"""
import time

import serial
from robot.api import logger
from robot.api.deco import keyword, library
from serial.tools import list_ports

# DLE EOT n: pergunta de estado em tempo real (manual, páginas 3 e 7).
TIPOS_DE_ESTADO = {"impressora": 1, "offline": 2, "erro": 3, "papel": 4}

# Significado de cada bit, por tipo de estado (manual, página 7).
BITS_DE_ESTADO = {
    "impressora": {"gaveta_fechada": 0x04, "erro_ou_aviso": 0x08},
    "offline": {"tampa_aberta": 0x04, "avanco_pressionado": 0x08, "sem_papel": 0x20, "erro_ou_aviso": 0x40},
    "erro": {"erro_de_corte": 0x08, "algum_erro": 0x20, "algum_aviso": 0x40},
    "papel": {"pouco_papel": 0x0C, "sem_papel": 0x60},
}

# Respostas DLE EOT 1 a 4 de cada condição do simulador.
CONDICOES_SIMULADAS = {
    "normal": {1: 0x16, 2: 0x12, 3: 0x12, 4: 0x12},
    "pouco papel": {1: 0x16, 2: 0x12, 3: 0x12, 4: 0x1E},
    "sem papel": {1: 0x1E, 2: 0x72, 3: 0x12, 4: 0x7E},
    "tampa aberta": {1: 0x1E, 2: 0x56, 3: 0x12, 4: 0x12},
    "erro de corte": {1: 0x1E, 2: 0x52, 3: 0x3A, 4: 0x12},
}

CARACTERES_CODE39 = set("0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ $%+-./")
VELOCIDADES_PADRAO = (115200, 9600)


class ImpressoraSimulada:
    """Imita a porta serial da impressora: guarda o que recebe e responde estado e tarefa."""

    def __init__(self):
        self.condicao = "normal"
        self._respostas = bytearray()
        self.is_open = True

    def write(self, dados):
        self._responder(bytes(dados))
        return len(dados)

    def read(self, quantidade=1):
        resposta = bytes(self._respostas[:quantidade])
        del self._respostas[:quantidade]
        return resposta

    def reset_input_buffer(self):
        self._respostas.clear()

    def flush(self):
        """Nada a descarregar no simulador."""

    def close(self):
        self.is_open = False

    def _responder(self, dados):
        estados = CONDICOES_SIMULADAS[self.condicao]
        for inicio in range(len(dados) - 2):
            if dados[inicio:inicio + 2] == b"\x10\x04" and dados[inicio + 2] in estados:
                self._respostas.append(estados[dados[inicio + 2]])
        marcador = dados.find(b"\x1d\x28\x48\x06\x00\x30\x30")
        if marcador >= 0:
            identificador = dados[marcador + 7:marcador + 11]
            self._respostas.extend(b"\x37\x22" + identificador + b"\x00")


@library(scope="GLOBAL", auto_keywords=False)
class ImpressoraPerto:
    """Keywords de ação da impressora Perto. As verificações ficam no Robot."""

    def __init__(self):
        self._porta = None
        self._conexao = None
        self._enviados = bytearray()

    # ------------------------------------------------------------ conexão
    @keyword("Listar portas seriais")
    def listar_portas_seriais(self):
        """Devolve as portas COM encontradas, com descrição e identificação do hardware."""
        return [f"{p.device} | {p.description} | {p.hwid}" for p in list_ports.comports()]

    @keyword("Conectar à impressora")
    def conectar(self, conexao="simulado", porta="", baud="115200"):
        """Abre a conexão e confirma que a impressora responde ao pedido de estado.

        ``conexao`` é ``simulado`` ou ``serial``. Com ``serial`` e ``porta`` vazia,
        a porta é descoberta pela descrição do adaptador USB-serial. ``baud`` vazio
        tenta 115200 e depois 9600.
        """
        self.desconectar()
        self._enviados.clear()
        if conexao == "simulado":
            self._porta = ImpressoraSimulada()
            self._conexao = "simulador em memória"
            return self._conexao
        if conexao != "serial":
            raise ValueError(f"Conexão '{conexao}' desconhecida: use simulado ou serial.")
        nome = str(porta).strip() or self._descobrir_porta()
        velocidades = [int(baud)] if str(baud).strip() else list(VELOCIDADES_PADRAO)
        for velocidade in velocidades:
            self._porta = self._abrir_serial(nome, velocidade)
            if self._responde_estado():
                self._conexao = f"{nome} a {velocidade} bps"
                return self._conexao
            self.desconectar()
        raise AssertionError(
            f"A impressora em {nome} não respondeu em {velocidades} bps. "
            "Confira se está ligada, com papel e com a tampa fechada."
        )

    @keyword("Desconectar da impressora")
    def desconectar(self):
        """Fecha a conexão, se houver uma aberta."""
        if self._porta is not None and self._porta.is_open:
            self._porta.close()
        self._porta = None

    # ------------------------------------------------------------ envio
    @keyword("Enviar comando")
    def enviar_comando(self, bytes_hex):
        """Envia bytes escritos em hexadecimal, separados por espaço. Exemplo: ``1B 40``."""
        self._enviar(bytes.fromhex(str(bytes_hex)))

    @keyword("Enviar texto")
    def enviar_texto(self, texto):
        """Envia o texto na tabela de caracteres 850, que aceita acentos do português."""
        self._enviar(str(texto).encode("cp850"))

    @keyword("Converter texto para bytes")
    def converter_texto_para_bytes(self, texto):
        """Devolve, em hexadecimal, os bytes que ``Enviar texto`` envia para o texto."""
        return str(texto).encode("cp850").hex(" ").upper()

    @keyword("Imprimir QR Code")
    def imprimir_qr_code(self, conteudo, tamanho=6):
        """Imprime um QR Code modelo 2, correção M, centralizado (comandos GS ( k)."""
        dados = str(conteudo).encode("utf-8")
        modulo = max(1, min(int(tamanho), 16))
        tamanho_dados = len(dados) + 3
        self._enviar(b"".join((
            bytes((0x1B, 0x61, 0x01)),
            bytes((0x1D, 0x28, 0x6B, 0x04, 0x00, 0x31, 0x41, 0x32, 0x00)),
            bytes((0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x43, modulo)),
            bytes((0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x45, 0x31)),
            bytes((0x1D, 0x28, 0x6B, tamanho_dados & 0xFF, tamanho_dados >> 8, 0x31, 0x50, 0x30)) + dados,
            bytes((0x1D, 0x28, 0x6B, 0x03, 0x00, 0x31, 0x51, 0x30)),
            bytes((0x0D, 0x0A)),
        )))

    @keyword("Imprimir código de barras")
    def imprimir_codigo_de_barras(self, conteudo):
        """Imprime um CODE39 centralizado, com o texto legível abaixo das barras."""
        texto = str(conteudo).strip().upper()
        invalidos = sorted(set(texto) - CARACTERES_CODE39)
        if not texto or invalidos:
            raise ValueError(f"CODE39 não aceita os caracteres {invalidos or 'vazio'}.")
        self._enviar(bytes((
            0x1B, 0x61, 0x01,
            0x1D, 0x48, 0x02,
            0x1D, 0x68, 0x50,
            0x1D, 0x77, 0x03,
            0x1D, 0x6B, 0x45, len(texto),
        )) + texto.encode("ascii") + bytes((0x0D, 0x0A)))

    # ------------------------------------------------------------ leitura
    @keyword("Ler estado")
    def ler_estado(self, tipo):
        """Pergunta o estado (DLE EOT) e devolve cada bit com nome.

        ``tipo`` é ``impressora``, ``offline``, ``erro`` ou ``papel``. O retorno é
        um dicionário, por exemplo ``{'pouco_papel': False, 'sem_papel': False, 'byte': '0x12'}``.
        """
        if tipo not in TIPOS_DE_ESTADO:
            raise ValueError(f"Tipo de estado '{tipo}' desconhecido: use {list(TIPOS_DE_ESTADO)}.")
        valor = self._perguntar_estado(TIPOS_DE_ESTADO[tipo])
        estado = {nome: bool(valor & mascara) for nome, mascara in BITS_DE_ESTADO[tipo].items()}
        estado["byte"] = f"0x{valor:02X}"
        logger.info(f"Estado {tipo}: {estado}")
        return estado

    @keyword("Pedir confirmação da tarefa")
    def pedir_confirmacao_da_tarefa(self, identificador="0001", espera=5):
        """Pede à impressora que avise quando terminar o último comando (GS ( H).

        Devolve o identificador confirmado, ou texto vazio se não houver resposta
        dentro de ``espera`` segundos.
        """
        codigo = str(identificador).encode("ascii")
        if len(codigo) != 4:
            raise ValueError("O identificador da tarefa precisa ter 4 caracteres.")
        self._exigir_conexao()
        self._porta.reset_input_buffer()
        self._enviar(bytes((0x1D, 0x28, 0x48, 0x06, 0x00, 0x30, 0x30)) + codigo)
        resposta = self._ler_ate(7, float(espera))
        logger.info(f"Resposta da tarefa: {resposta.hex(' ').upper() or 'nenhuma'}")
        if resposta[:2] == b"\x37\x22" and resposta[-1:] == b"\x00":
            return resposta[2:6].decode("ascii")
        return ""

    @keyword("Bytes enviados")
    def bytes_enviados(self):
        """Tudo o que foi enviado desde a conexão ou a última limpeza, em hexadecimal."""
        return self._enviados.hex(" ").upper()

    @keyword("Limpar bytes enviados")
    def limpar_bytes_enviados(self):
        """Esquece os bytes enviados até aqui."""
        self._enviados.clear()

    # ------------------------------------------------------------ simulador
    @keyword("Simular condição")
    def simular_condicao(self, condicao):
        """Faz o simulador responder como em ``condicao``: normal, pouco papel,
        sem papel, tampa aberta ou erro de corte. Só vale no modo simulado.
        """
        if not isinstance(self._porta, ImpressoraSimulada):
            raise AssertionError("Simular condição só funciona com a conexão simulado.")
        if condicao not in CONDICOES_SIMULADAS:
            raise ValueError(f"Condição '{condicao}' desconhecida: use {list(CONDICOES_SIMULADAS)}.")
        self._porta.condicao = condicao

    # ------------------------------------------------------------ internos
    def _enviar(self, dados):
        self._exigir_conexao()
        self._porta.write(dados)
        self._porta.flush()
        self._enviados.extend(dados)

    def _perguntar_estado(self, numero):
        self._exigir_conexao()
        self._porta.reset_input_buffer()
        self._porta.write(bytes((0x10, 0x04, numero)))
        self._porta.flush()
        resposta = self._ler_ate(1, 1.0)
        if len(resposta) != 1 or (resposta[0] & 0x93) != 0x12:
            raise AssertionError(
                f"Resposta de estado inválida para DLE EOT {numero}: {resposta.hex(' ') or 'nenhuma'}."
            )
        return resposta[0]

    def _responde_estado(self):
        try:
            self._perguntar_estado(1)
            return True
        except AssertionError:
            return False

    def _ler_ate(self, quantidade, espera):
        limite = time.monotonic() + espera
        recebido = b""
        while len(recebido) < quantidade and time.monotonic() < limite:
            recebido += self._porta.read(quantidade - len(recebido))
        return recebido

    def _exigir_conexao(self):
        if self._porta is None or not self._porta.is_open:
            raise AssertionError("A impressora não está conectada: use Conectar à impressora.")

    @staticmethod
    def _abrir_serial(nome, velocidade):
        return serial.Serial(
            port=nome, baudrate=velocidade, bytesize=serial.EIGHTBITS,
            parity=serial.PARITY_NONE, stopbits=serial.STOPBITS_ONE,
            timeout=0.2, write_timeout=2,
        )

    @staticmethod
    def _descobrir_porta():
        portas = list(list_ports.comports())
        candidatas = [
            p.device for p in portas
            if any(chave in f"{p.description} {p.manufacturer} {p.hwid}".lower()
                   for chave in ("perto", "ftdi", "usb serial"))
        ]
        if len(candidatas) == 1:
            return candidatas[0]
        encontradas = ", ".join(f"{p.device} ({p.description})" for p in portas) or "nenhuma"
        raise AssertionError(
            f"Não foi possível escolher a porta da impressora. Informe PORTA. Portas: {encontradas}."
        )
