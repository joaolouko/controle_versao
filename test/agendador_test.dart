import 'package:controle_versao/src/agendador.dart';
import 'package:test/test.dart';

Pipeline p(int id, String dev, String inicio, String fim) => Pipeline(
      id: id,
      desenvolvedor: dev,
      inicio: Horario.parse(inicio),
      fim: Horario.parse(fim),
    );

List<Pipeline> exemploPdf() => [
      p(1, 'João', '08:00', '08:30'),
      p(2, 'Maria', '08:15', '08:45'),
      p(3, 'Carlos', '08:40', '09:10'),
      p(4, 'Ana', '09:00', '09:20'),
      p(5, 'Lucas', '09:15', '09:45'),
    ];

void main() {
  group('Horario', () {
    test('parse aceita limites 00:00 e 23:59', () {
      expect(Horario.parse('00:00').toString(), '00:00');
      expect(Horario.parse('23:59').toString(), '23:59');
    });

    test('compareTo ordena pelos minutos', () {
      expect(Horario.parse('08:30').compareTo(Horario.parse('09:00')),
          lessThan(0));
      expect(Horario.parse('08:30').compareTo(Horario.parse('08:30')), 0);
    });

    test('parse rejeita formatos e valores inválidos', () {
      for (final invalido in ['8:30', '08:3', '0830', 'abc', '', '24:00', '08:60']) {
        expect(() => Horario.parse(invalido), throwsFormatException,
            reason: 'deveria rejeitar "$invalido"');
      }
    });
  });

  group('Pipeline', () {
    test('fim igual ao início lança ArgumentError', () {
      expect(() => p(1, 'João', '08:00', '08:00'), throwsArgumentError);
    });

    test('fim anterior ao início lança ArgumentError', () {
      expect(() => p(1, 'João', '09:00', '08:00'), throwsArgumentError);
    });
  });

  group('agendarPipelines', () {
    test('exemplo do PDF seleciona 1, 3 e 5 com total 3', () {
      final r = agendarPipelines(exemploPdf());
      expect(r.selecionados.map((e) => e.id), [1, 3, 5]);
      expect(r.total, 3);
      expect(r.descartados.map((e) => e.id), [2, 4]);
    });

    test('lista vazia gera resultado vazio', () {
      final r = agendarPipelines([]);
      expect(r.selecionados, isEmpty);
      expect(r.descartados, isEmpty);
      expect(r.total, 0);
    });

    test('atividades encostadas (fim == início seguinte) são ambas aceitas', () {
      final r = agendarPipelines([
        p(1, 'João', '08:00', '08:30'),
        p(2, 'Maria', '08:30', '09:00'),
      ]);
      expect(r.selecionados.map((e) => e.id), [1, 2]);
      expect(r.descartados, isEmpty);
    });

    test('empate de término desempata pelo id (determinístico)', () {
      final r = agendarPipelines([
        p(2, 'Maria', '08:00', '09:00'),
        p(1, 'João', '08:30', '09:00'),
      ]);
      expect(r.selecionados.map((e) => e.id), [1]);
      expect(r.descartados.map((e) => e.id), [2]);
    });

    test('entrada fora de ordem produz o mesmo resultado', () {
      final embaralhada = [
        p(5, 'Lucas', '09:15', '09:45'),
        p(2, 'Maria', '08:15', '08:45'),
        p(4, 'Ana', '09:00', '09:20'),
        p(1, 'João', '08:00', '08:30'),
        p(3, 'Carlos', '08:40', '09:10'),
      ];
      final r = agendarPipelines(embaralhada);
      expect(r.selecionados.map((e) => e.id), [1, 3, 5]);
    });

    test('não altera a lista de entrada', () {
      final entrada = exemploPdf().reversed.toList();
      final copia = List<Pipeline>.of(entrada);
      agendarPipelines(entrada);
      expect(entrada, orderedEquals(copia));
    });
  });

  group('formatarCronograma', () {
    test('gera o texto exato do exemplo do PDF', () {
      final texto = formatarCronograma(agendarPipelines(exemploPdf()));
      expect(
        texto,
        'Cronograma de Execução no Servidor CI/CD:\n'
        '1. Pipeline 1 (Dev João) - 08:00 às 08:30\n'
        '2. Pipeline 3 (Dev Carlos) - 08:40 às 09:10\n'
        '3. Pipeline 5 (Dev Lucas) - 09:15 às 09:45\n'
        '\n'
        'Total de atividades selecionadas: 3',
      );
    });

    test('lista vazia mostra total 0', () {
      final texto = formatarCronograma(agendarPipelines([]));
      expect(
        texto,
        'Cronograma de Execução no Servidor CI/CD:\n'
        '\n'
        'Total de atividades selecionadas: 0',
      );
    });
  });

  group('lerPipelinesCsv', () {
    test('lê CSV válido com comentários, linhas vazias e \\r\\n', () {
      const csv = 'id,desenvolvedor,inicio,fim\r\n'
          '# comentário\r\n'
          '\r\n'
          '1,João,08:00,08:30\r\n'
          '2,Maria,08:15,08:45\r\n';
      final lista = lerPipelinesCsv(csv);
      expect(lista.length, 2);
      expect(lista[0].id, 1);
      expect(lista[0].desenvolvedor, 'João');
      expect(lista[0].inicio.toString(), '08:00');
      expect(lista[1].fim.toString(), '08:45');
    });

    test('campo com número de colunas errado informa a linha', () {
      const csv = 'id,desenvolvedor,inicio,fim\n'
          '1,João,08:00,08:30\n'
          '2,Maria,08:15\n';
      expect(
        () => lerPipelinesCsv(csv),
        throwsA(isA<FormatException>()
            .having((e) => e.message, 'message', contains('Linha 3'))),
      );
    });

    test('horário inválido informa a linha', () {
      const csv = 'id,desenvolvedor,inicio,fim\n'
          '1,João,25:00,08:30\n';
      expect(
        () => lerPipelinesCsv(csv),
        throwsA(isA<FormatException>()
            .having((e) => e.message, 'message', contains('Linha 2'))),
      );
    });

    test('fim não posterior ao início informa a linha', () {
      const csv = 'id,desenvolvedor,inicio,fim\n'
          '1,João,08:30,08:00\n';
      expect(
        () => lerPipelinesCsv(csv),
        throwsA(isA<FormatException>()
            .having((e) => e.message, 'message', contains('Linha 2'))),
      );
    });

    test('id não numérico informa a linha', () {
      const csv = 'id,desenvolvedor,inicio,fim\n'
          'x,João,08:00,08:30\n';
      expect(() => lerPipelinesCsv(csv), throwsFormatException);
    });

    test('id duplicado informa a linha', () {
      const csv = 'id,desenvolvedor,inicio,fim\n'
          '1,João,08:00,08:30\n'
          '2,Maria,08:15,08:45\n'
          '1,Carlos,09:00,09:30\n';
      expect(
        () => lerPipelinesCsv(csv),
        throwsA(isA<FormatException>()
            .having((e) => e.message, 'message', allOf(contains('Linha 4'), contains('duplicado')))),
      );
    });

    test('cabeçalho errado lança FormatException', () {
      expect(
        () => lerPipelinesCsv('nome,inicio\n1,João,08:00,08:30\n'),
        throwsFormatException,
      );
    });
  });
}
