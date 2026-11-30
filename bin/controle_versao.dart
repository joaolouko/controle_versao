// Ponto de entrada da Plataforma de Controle de Versão.
//
// Uso (a partir da pasta do projeto):
//   dart run                                  -> menu interativo
//   dart run bin/controle_versao.dart demo    -> roda os dois exemplos do PDF
//   dart run bin/controle_versao.dart diff <versaoA> <versaoB> [--tabela]
//   dart run bin/controle_versao.dart agendar <pipelines.csv>

import 'dart:convert';
import 'dart:io';

import 'package:controle_versao/controle_versao.dart';
import 'package:path/path.dart' as p;

final _exemploA = _caminhoExemplo('versao_a.py');
final _exemploB = _caminhoExemplo('versao_b.py');
final _exemploCsv = _caminhoExemplo('pipelines.csv');

/// Localiza um arquivo da pasta `exemplos/` independentemente de onde o
/// programa foi iniciado (raiz do projeto, pasta `bin/`, botão Run da IDE
/// ou executável compilado). Procura a partir da pasta atual, da pasta do
/// script e da pasta do executável, subindo pelos diretórios-pai.
String _caminhoExemplo(String nome) {
  final pontosDePartida = <String>[
    Directory.current.path,
    if (Platform.script.scheme == 'file')
      p.dirname(Platform.script.toFilePath()),
    p.dirname(Platform.resolvedExecutable),
  ];

  for (final inicio in pontosDePartida) {
    var dir = p.normalize(p.absolute(inicio));
    while (true) {
      final candidato = p.join(dir, 'exemplos', nome);
      if (File(candidato).existsSync()) {
        return p.relative(candidato);
      }
      final pai = p.dirname(dir);
      if (pai == dir) break;
      dir = pai;
    }
  }
  // Não encontrado: devolve o caminho padrão para que a mensagem de erro
  // mostre onde o arquivo era esperado.
  return p.join('exemplos', nome);
}

void main(List<String> args) {
  stdout.encoding = utf8;

  try {
    if (args.isEmpty) {
      _menu();
      return;
    }
    switch (args.first) {
      case 'demo':
        _executarDiff(_exemploA, _exemploB, mostrarTabela: true);
        _executarAgendamento(_exemploCsv);
      case 'diff' when args.length >= 3:
        _executarDiff(args[1], args[2],
            mostrarTabela: args.contains('--tabela'));
      case 'agendar' when args.length >= 2:
        _executarAgendamento(args[1]);
      default:
        _ajuda();
        exitCode = 64;
    }
  } on FileSystemException catch (e) {
    stderr.writeln('Erro ao ler arquivo: ${e.path ?? ''} (${e.message})');
    exitCode = 1;
  } on FormatException catch (e) {
    stderr.writeln('Entrada inválida: ${e.message}');
    exitCode = 1;
  } on ArgumentError catch (e) {
    stderr.writeln('Entrada inválida: ${e.message}');
    exitCode = 1;
  }
}

// ---------------------------------------------------------------------------
// Fase 1 — Diff (Programação Dinâmica)
// ---------------------------------------------------------------------------

void _executarDiff(String caminhoA, String caminhoB,
    {bool mostrarTabela = false}) {
  final versaoA = lerLinhas(File(caminhoA).readAsStringSync());
  final versaoB = lerLinhas(File(caminhoB).readAsStringSync());

  _titulo('FASE 1 — Algoritmo Diff (Programação Dinâmica / LCS)');

  print('Versão A ($caminhoA):');
  _imprimirNumerado(versaoA);
  print('');
  print('Versão B ($caminhoB):');
  _imprimirNumerado(versaoB);
  print('');

  final resultado = calcularDiff(versaoA, versaoB);

  if (mostrarTabela) {
    print('Tabela da Programação Dinâmica (LCS de linhas):');
    print(formatarTabela(resultado, versaoA, versaoB));
    print('');
  }

  print('Resultado do diff:');
  for (final linha in resultado.linhas) {
    print(linha.formatar());
  }
  print('');
  print('Linhas em comum (LCS): ${resultado.tamanhoLcs}'
      ' | Inserções (+): ${resultado.adicoes}'
      ' | Deleções (-): ${resultado.remocoes}');
}

void _imprimirNumerado(List<String> linhas) {
  if (linhas.isEmpty) {
    print('   (arquivo vazio)');
    return;
  }
  final largura = linhas.length.toString().length;
  for (var i = 0; i < linhas.length; i++) {
    print('${(i + 1).toString().padLeft(largura + 2)} | ${linhas[i]}');
  }
}

// ---------------------------------------------------------------------------
// Fase 2 — Agendamento CI/CD (Algoritmo Guloso)
// ---------------------------------------------------------------------------

void _executarAgendamento(String caminhoCsv) {
  final pipelines = lerPipelinesCsv(File(caminhoCsv).readAsStringSync());

  _titulo('FASE 2 — Agendamento de CI/CD (Algoritmo Guloso)');

  print('Pipelines submetidos ($caminhoCsv):');
  for (final p in pipelines) {
    print('  Pipeline ${p.id} (Dev ${p.desenvolvedor}): '
        'Início ${p.inicio} | Fim ${p.fim}');
  }
  print('');

  final resultado = agendarPipelines(pipelines);
  print(formatarCronograma(resultado));

  if (resultado.descartados.isNotEmpty) {
    print('');
    print('Descartados por conflito de horário:');
    for (final p in resultado.descartados) {
      print('  Pipeline ${p.id} (Dev ${p.desenvolvedor}) - '
          '${p.inicio} às ${p.fim}');
    }
  }
}

// ---------------------------------------------------------------------------
// Menu interativo
// ---------------------------------------------------------------------------

void _menu() {
  while (true) {
    print('');
    print('=== Plataforma de Controle de Versão ===');
    print('1) Diff — exemplo do enunciado');
    print('2) Diff — informar dois arquivos');
    print('3) Agendamento CI/CD — exemplo do enunciado');
    print('4) Agendamento CI/CD — informar arquivo CSV');
    print('5) Demonstração completa (com tabela da PD)');
    print('0) Sair');
    stdout.write('Opção: ');

    final opcao = stdin.readLineSync()?.trim();
    if (opcao == null || opcao == '0') return;

    try {
      switch (opcao) {
        case '1':
          _executarDiff(_exemploA, _exemploB,
              mostrarTabela: _perguntarSimNao('Mostrar tabela da PD?'));
        case '2':
          final a = _perguntar('Caminho da Versão A: ');
          final b = _perguntar('Caminho da Versão B: ');
          _executarDiff(a, b,
              mostrarTabela: _perguntarSimNao('Mostrar tabela da PD?'));
        case '3':
          _executarAgendamento(_exemploCsv);
        case '4':
          _executarAgendamento(_perguntar('Caminho do CSV: '));
        case '5':
          _executarDiff(_exemploA, _exemploB, mostrarTabela: true);
          _executarAgendamento(_exemploCsv);
        default:
          print('Opção inválida.');
      }
    } on FileSystemException catch (e) {
      print('Erro ao ler arquivo: ${e.path ?? ''} (${e.message})');
    } on FormatException catch (e) {
      print('Entrada inválida: ${e.message}');
    } on ArgumentError catch (e) {
      print('Entrada inválida: ${e.message}');
    }
  }
}

String _perguntar(String texto) {
  stdout.write(texto);
  return stdin.readLineSync()?.trim() ?? '';
}

bool _perguntarSimNao(String texto) {
  final resposta = _perguntar('$texto (s/N): ').toLowerCase();
  return resposta == 's' || resposta == 'sim';
}

void _titulo(String texto) {
  final linha = '=' * texto.length;
  print('');
  print(linha);
  print(texto);
  print(linha);
  print('');
}

void _ajuda() {
  stderr.writeln('Uso:');
  stderr.writeln('  dart run                                   (menu)');
  stderr.writeln('  dart run bin/controle_versao.dart demo');
  stderr.writeln(
      '  dart run bin/controle_versao.dart diff <versaoA> <versaoB> [--tabela]');
  stderr.writeln('  dart run bin/controle_versao.dart agendar <pipelines.csv>');
}
