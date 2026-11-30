// Agendamento de pipelines CI/CD num único servidor.
//
// Problema: vários pipelines querem usar o servidor em janelas de tempo
// [início, fim). Como o servidor executa só um por vez, queremos o MAIOR
// número de pipelines que não se sobrepõem (Seleção de Atividades).
//
// Algoritmo guloso:
//   1. Ordena os pipelines pelo horário de término (O(n log n)).
//   2. Percorre a lista e escolhe sempre o próximo pipeline compatível com
//      o último escolhido (início >= término do último). Encostar é permitido.
//
// Por que a escolha gulosa é ótima?
//   Escolher o pipeline que termina mais cedo deixa a maior folga possível
//   para os seguintes. Se uma solução ótima começasse com outro pipeline,
//   trocar o primeiro dela pelo que termina mais cedo continuaria válido e
//   não reduziria o total (argumento de troca). Por isso o guloso atinge o
//   máximo.
//
// Complexidade: O(n log n) de tempo (dominado pela ordenação) e O(n) de
// memória extra para as listas de resultado.

/// Horário do dia, guardado como minutos desde 00:00 (imutável).
class Horario implements Comparable<Horario> {
  /// Minutos desde 00:00, entre 0 e 1439.
  final int minutos;

  const Horario._(this.minutos);

  /// Converte um texto no formato 'HH:MM' (00:00 a 23:59).
  ///
  /// Lança [FormatException] se o formato for inválido ou o horário for
  /// inexistente (ex.: '24:00' ou '08:60').
  factory Horario.parse(String texto) {
    final casamento = RegExp(r'^(\d{2}):(\d{2})$').firstMatch(texto);
    if (casamento == null) {
      throw FormatException(
          'Horário inválido (use HH:MM): "$texto"');
    }
    final horas = int.parse(casamento.group(1)!);
    final min = int.parse(casamento.group(2)!);
    if (horas > 23 || min > 59) {
      throw FormatException(
          'Horário fora do intervalo 00:00–23:59: "$texto"');
    }
    return Horario._(horas * 60 + min);
  }

  @override
  int compareTo(Horario outro) => minutos.compareTo(outro.minutos);

  @override
  bool operator ==(Object other) =>
      other is Horario && other.minutos == minutos;

  @override
  int get hashCode => minutos.hashCode;

  @override
  String toString() {
    final horas = (minutos ~/ 60).toString().padLeft(2, '0');
    final min = (minutos % 60).toString().padLeft(2, '0');
    return '$horas:$min';
  }
}

/// Um pipeline de CI/CD que pede o servidor no intervalo [inicio, fim).
///
/// Os horários são dentro de um mesmo dia: não há suporte a intervalos que
/// cruzam a meia-noite (ex.: 23:30–00:30 é rejeitado).
class Pipeline {
  final int id;
  final String desenvolvedor;
  final Horario inicio;
  final Horario fim;

  /// Lança [ArgumentError] se [fim] não for posterior a [inicio].
  Pipeline({
    required this.id,
    required this.desenvolvedor,
    required this.inicio,
    required this.fim,
  }) {
    if (fim.compareTo(inicio) <= 0) {
      throw ArgumentError(
          'O fim ($fim) deve ser maior que o início ($inicio) do pipeline $id');
    }
  }
}

/// Resultado do agendamento: quem roda e quem foi descartado.
class ResultadoAgendamento {
  final List<Pipeline> selecionados;
  final List<Pipeline> descartados;

  const ResultadoAgendamento({
    required this.selecionados,
    required this.descartados,
  });

  /// Quantidade de pipelines selecionados.
  int get total => selecionados.length;
}

/// Seleciona o maior conjunto de pipelines sem sobreposição.
///
/// Não altera a lista recebida. Em caso de empate no término, desempata
/// pelo [Pipeline.id] para o resultado ser determinístico.
ResultadoAgendamento agendarPipelines(List<Pipeline> pipelines) {
  // Cópia ordenada por término (O(n log n)); a entrada permanece intacta.
  final ordenados = List<Pipeline>.of(pipelines)
    ..sort((a, b) {
      final porFim = a.fim.compareTo(b.fim);
      return porFim != 0 ? porFim : a.id.compareTo(b.id);
    });

  final selecionados = <Pipeline>[];
  final descartados = <Pipeline>[];
  Horario? ultimoFim;

  // Varredura única (O(n)): escolhe o primeiro compatível com o último escolhido.
  for (final p in ordenados) {
    if (ultimoFim == null || p.inicio.compareTo(ultimoFim) >= 0) {
      selecionados.add(p);
      ultimoFim = p.fim;
    } else {
      descartados.add(p);
    }
  }

  return ResultadoAgendamento(
    selecionados: List.unmodifiable(selecionados),
    descartados: List.unmodifiable(descartados),
  );
}

/// Gera o texto do cronograma selecionado, uma atividade por linha.
String formatarCronograma(ResultadoAgendamento r) {
  final linhas = <String>['Cronograma de Execução no Servidor CI/CD:'];

  for (var i = 0; i < r.selecionados.length; i++) {
    final p = r.selecionados[i];
    linhas.add(
        '${i + 1}. Pipeline ${p.id} (Dev ${p.desenvolvedor}) - ${p.inicio} às ${p.fim}');
  }

  linhas.add('');
  linhas.add('Total de atividades selecionadas: ${r.total}');
  return linhas.join('\n');
}

/// Lê pipelines de um CSV com cabeçalho `id,desenvolvedor,inicio,fim`.
///
/// Ignora linhas vazias e linhas que começam com '#'. Aceita quebras
/// de linha '\n' ou '\r\n'. Erros lançam [FormatException] com o número
/// da linha (contando a partir de 1, incluindo comentários e vazias),
/// inclusive ids duplicados.
///
/// Limitações (CSV simples, feito para a apresentação):
///   - Não há suporte a aspas: vírgula dentro do nome do desenvolvedor não
///     é permitida, pois quebraria a separação por colunas.
///   - Horários são dentro de um mesmo dia: não cruzam a meia-noite. Um
///     pipeline 23:30–00:30 é rejeitado, pois fim (00:30) < início (23:30).
List<Pipeline> lerPipelinesCsv(String conteudo) {
  const cabecalhoEsperado = 'id,desenvolvedor,inicio,fim';
  final linhas = conteudo.split(RegExp(r'\r?\n'));
  final pipelines = <Pipeline>[];
  final idsVistos = <int>{};
  var cabecalhoLido = false;

  for (var i = 0; i < linhas.length; i++) {
    final numero = i + 1;
    final linha = linhas[i].trim();

    if (linha.isEmpty || linha.startsWith('#')) continue;

    if (!cabecalhoLido) {
      if (linha != cabecalhoEsperado) {
        throw FormatException(
            'Linha $numero: cabeçalho esperado "$cabecalhoEsperado", encontrado "$linha"');
      }
      cabecalhoLido = true;
      continue;
    }

    final campos = linha.split(',').map((c) => c.trim()).toList();
    if (campos.length != 4) {
      throw FormatException(
          'Linha $numero: esperados 4 campos, encontrados ${campos.length}');
    }

    final id = int.tryParse(campos[0]);
    if (id == null) {
      throw FormatException('Linha $numero: id inválido "${campos[0]}"');
    }
    if (!idsVistos.add(id)) {
      throw FormatException('Linha $numero: id $id duplicado');
    }
    if (campos[1].isEmpty) {
      throw FormatException('Linha $numero: desenvolvedor vazio');
    }

    try {
      pipelines.add(Pipeline(
        id: id,
        desenvolvedor: campos[1],
        inicio: Horario.parse(campos[2]),
        fim: Horario.parse(campos[3]),
      ));
    } on FormatException catch (e) {
      throw FormatException('Linha $numero: ${e.message}');
    } on ArgumentError catch (e) {
      throw FormatException('Linha $numero: ${e.message}');
    }
  }

  if (!cabecalhoLido) {
    throw FormatException('Cabeçalho "$cabecalhoEsperado" ausente');
  }
  return pipelines;
}
