import 'dart:math';

import 'package:controle_versao/src/diff_lcs.dart';
import 'package:test/test.dart';

/// LCS por força bruta (recursão simples, sem tabela), usada só para conferir
/// o resultado da PD nos testes de propriedade.
int _lcsForcaBruta(List<String> a, List<String> b, int i, int j) {
  if (i == a.length || j == b.length) return 0;
  if (a[i] == b[j]) return 1 + _lcsForcaBruta(a, b, i + 1, j + 1);
  return max(_lcsForcaBruta(a, b, i + 1, j), _lcsForcaBruta(a, b, i, j + 1));
}

void main() {
  final versaoA = [
    'def calcular_total(valor):',
    '    taxa = 0.1',
    '    return valor + taxa',
  ];
  final versaoB = [
    'def calcular_total(valor):',
    '    taxa = 0.15',
    '    frete = 5.0',
    '    return valor + taxa + frete',
  ];

  group('calcularDiff - exemplo do PDF', () {
    test('gera exatamente a saída do PDF', () {
      final resultado = calcularDiff(versaoA, versaoB);

      expect(resultado.linhas.map((l) => l.formatar()).toList(), [
        '  def calcular_total(valor):',
        '-     taxa = 0.1',
        '+     taxa = 0.15',
        '+     frete = 5.0',
        '-     return valor + taxa',
        '+     return valor + taxa + frete',
      ]);
    });

    test('LCS, adições e remoções estão corretas', () {
      final resultado = calcularDiff(versaoA, versaoB);

      expect(resultado.tamanhoLcs, 1);
      expect(resultado.lcs, ['def calcular_total(valor):']);
      expect(resultado.remocoes, 2);
      expect(resultado.adicoes, 3);
    });
  });

  group('similaridadeLinhas', () {
    test('linhas idênticas têm similaridade 1', () {
      expect(similaridadeLinhas('abc', 'abc'), 1.0);
    });

    test('linhas sem caractere em comum têm similaridade 0', () {
      expect(similaridadeLinhas('abc', 'xyz'), 0.0);
    });
  });

  group('alinhamento dentro do bloco', () {
    test('bloco só com remoções', () {
      final resultado = calcularDiff(['keep', 'x', 'y'], ['keep']);

      expect(resultado.linhas.map((l) => l.formatar()).toList(), [
        '  keep',
        '- x',
        '- y',
      ]);
    });

    test('bloco só com adições', () {
      final resultado = calcularDiff(['keep'], ['keep', 'y', 'z']);

      expect(resultado.linhas.map((l) => l.formatar()).toList(), [
        '  keep',
        '+ y',
        '+ z',
      ]);
    });

    test('linhas sem similaridade: todas as remoções antes das adições', () {
      final resultado = calcularDiff(['aaa', 'bbb'], ['xxxx', 'zz']);

      expect(resultado.linhas.map((l) => l.formatar()).toList(), [
        '- aaa',
        '- bbb',
        '+ xxxx',
        '+ zz',
      ]);
    });
  });

  group('calcularDiff - casos de borda', () {
    test('arquivos iguais não têm adições nem remoções', () {
      final resultado = calcularDiff(versaoA, List.of(versaoA));

      expect(resultado.adicoes, 0);
      expect(resultado.remocoes, 0);
      expect(resultado.tamanhoLcs, versaoA.length);
      expect(
        resultado.linhas.every((l) => l.tipo == TipoOperacao.igual),
        isTrue,
      );
    });

    test('A vazio: todas as linhas de B são adicionadas', () {
      final resultado = calcularDiff([], versaoB);

      expect(resultado.tamanhoLcs, 0);
      expect(resultado.adicoes, versaoB.length);
      expect(resultado.remocoes, 0);
      expect(
        resultado.linhas.map((l) => l.texto).toList(),
        versaoB,
      );
    });

    test('B vazio: todas as linhas de A são removidas', () {
      final resultado = calcularDiff(versaoA, []);

      expect(resultado.tamanhoLcs, 0);
      expect(resultado.remocoes, versaoA.length);
      expect(resultado.adicoes, 0);
      expect(
        resultado.linhas.map((l) => l.texto).toList(),
        versaoA,
      );
    });

    test('ambos vazios: nenhuma linha e LCS zero', () {
      final resultado = calcularDiff([], []);

      expect(resultado.linhas, isEmpty);
      expect(resultado.tamanhoLcs, 0);
      expect(resultado.tabela, [
        [0],
      ]);
    });

    test('totalmente diferentes: nenhuma linha em comum', () {
      final resultado = calcularDiff(['a', 'b'], ['x', 'y', 'z']);

      expect(resultado.tamanhoLcs, 0);
      expect(resultado.lcs, isEmpty);
      expect(resultado.remocoes, 2);
      expect(resultado.adicoes, 3);
    });
  });

  group('construirTabelaLcs', () {
    test('tem dimensões (n+1) x (m+1) e primeira linha/coluna zeradas', () {
      final tabela = construirTabelaLcs(versaoA, versaoB);

      expect(tabela.length, versaoA.length + 1);
      expect(tabela.first.length, versaoB.length + 1);
      expect(tabela.first.every((v) => v == 0), isTrue);
      expect(tabela.every((linha) => linha.first == 0), isTrue);
    });

    test('valor final da tabela é o tamanho da LCS', () {
      final tabela = construirTabelaLcs(versaoA, versaoB);

      expect(tabela.last.last, 1);
      expect(tabela.last.last, calcularDiff(versaoA, versaoB).tamanhoLcs);
    });
  });

  group('formatarTabela', () {
    test('renderiza uma linha para cada prefixo de A', () {
      final resultado = calcularDiff(versaoA, versaoB);
      final texto = formatarTabela(resultado, versaoA, versaoB);

      // 1 linha de cabeçalho + (n + 1) linhas da tabela.
      final linhas = texto.trimRight().split('\n');
      expect(linhas.length, versaoA.length + 2);
    });
  });

  group('alinhamento - bloco misto (pares + soltas)', () {
    test('par similar sai junto, e a remoção solta vem antes da adição solta', () {
      final resultado = calcularDiff(
        ['same', 'aaa', 'qqq'],
        ['same', 'aab', 'zzz', 'www'],
      );

      expect(resultado.linhas.map((l) => l.formatar()).toList(), [
        '  same',
        '- aaa',
        '+ aab',
        '- qqq',
        '+ zzz',
        '+ www',
      ]);
    });
  });

  group('limite de pares do alinhamento', () {
    test('bloco grande pula o alinhamento: todas as - antes das +, rápido', () {
      final a = List.generate(400, (i) => 'a$i'.padRight(60, 'x'));
      final b = List.generate(400, (i) => 'b$i'.padRight(60, 'y'));

      final cronometro = Stopwatch()..start();
      final resultado = calcularDiff(a, b);
      cronometro.stop();

      final tipos = resultado.linhas.map((l) => l.tipo).toList();
      expect(tipos.take(400).every((t) => t == TipoOperacao.removida), isTrue);
      expect(tipos.skip(400).every((t) => t == TipoOperacao.adicionada), isTrue);
      expect(resultado.tamanhoLcs, 0);
      expect(cronometro.elapsed, lessThan(const Duration(seconds: 5)));
    });
  });

  group('propriedades (casos aleatórios com semente fixa)', () {
    test('2000 casos: reconstrução de A e B e LCS igual à força bruta', () {
      final random = Random(42);
      const alfabeto = ['a', 'b', 'c'];

      List<String> sorteio() => List.generate(
        random.nextInt(8),
        (_) => alfabeto[random.nextInt(alfabeto.length)],
      );

      for (var caso = 0; caso < 2000; caso++) {
        final a = sorteio();
        final b = sorteio();
        final resultado = calcularDiff(a, b);
        final descricao = 'caso $caso: A=$a B=$b';

        final reconstruiA = resultado.linhas
            .where((l) => l.tipo != TipoOperacao.adicionada)
            .map((l) => l.texto)
            .toList();
        final reconstruiB = resultado.linhas
            .where((l) => l.tipo != TipoOperacao.removida)
            .map((l) => l.texto)
            .toList();
        final iguais = resultado.linhas
            .where((l) => l.tipo == TipoOperacao.igual)
            .length;

        expect(reconstruiA, a, reason: descricao);
        expect(reconstruiB, b, reason: descricao);
        expect(iguais, resultado.tamanhoLcs, reason: descricao);
        expect(
          resultado.tamanhoLcs,
          _lcsForcaBruta(a, b, 0, 0),
          reason: descricao,
        );
      }
    });
  });

  group('lerLinhas', () {
    test('remove \\r final de cada linha (CRLF)', () {
      expect(lerLinhas('a\r\nb\r\n'), ['a', 'b']);
    });

    test('não gera linha vazia extra quando termina com quebra', () {
      expect(lerLinhas('a\nb\n'), ['a', 'b']);
      expect(lerLinhas('a\nb'), ['a', 'b']);
    });

    test('preserva linhas vazias internas e indentação', () {
      expect(lerLinhas('a\n\n    b\n'), ['a', '', '    b']);
    });

    test('conteúdo vazio resulta em lista vazia', () {
      expect(lerLinhas(''), isEmpty);
    });
  });
}
