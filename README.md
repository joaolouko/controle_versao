# Plataforma de Controle de Versão — Diff (PD) e Agendamento CI/CD (Guloso)

Trabalho Final — Projeto e Otimização de Algoritmos (UNESC, 2026.2).

## Estrutura

| Arquivo | Conteúdo |
|---|---|
| `lib/src/diff_lcs.dart` | **Fase 1** — LCS de linhas por Programação Dinâmica bottom-up, reconstrução do diff (`+`, `-`, ` `) e exibição da tabela |
| `lib/src/agendador.dart` | **Fase 2** — `Horario`, `Pipeline` e Seleção de Atividades gulosa (ordena por término) |
| `bin/controle_versao.dart` | Programa de terminal (menu interativo e modo por argumentos) |
| `exemplos/` | Entradas do enunciado: `versao_a.py`, `versao_b.py`, `pipelines.csv` |
| `test/` | Testes automatizados (exemplos do PDF, casos de borda, teste de propriedade do diff) |

## Como rodar

Use o Dart do fvm (Flutter 3.38.7 → Dart 3.10.7), a partir da pasta do projeto:

```powershell
fvm dart pub get
fvm dart run                                   # menu interativo
fvm dart run bin/controle_versao.dart demo     # os dois exemplos do PDF, com a tabela da PD
fvm dart run bin/controle_versao.dart diff exemplos/versao_a.py exemplos/versao_b.py --tabela
fvm dart run bin/controle_versao.dart agendar exemplos/pipelines.csv
fvm dart test
```

Se `dart test` falhar ao carregar os arquivos (acontece com caminhos de pasta muito longos no Windows), use `fvm dart test --compiler source`.

Para a apresentação, dá para gerar um executável que não precisa do Dart instalado:

```powershell
fvm dart compile exe bin/controle_versao.dart -o controle_versao.exe
```

Se os acentos saírem errados no terminal, rode `chcp 65001` antes.

## Fase 1 — Diff por LCS (Programação Dinâmica)

- Cada linha do arquivo é um elemento do vetor. `T[i][j]` = tamanho da LCS entre as `i` primeiras linhas de A e as `j` primeiras de B.
- Recorrência: `T[i][j] = T[i-1][j-1] + 1` se `A[i-1] == B[j-1]`; senão `max(T[i-1][j], T[i][j-1])`. Casos base: linha e coluna 0 valem 0.
- A tabela é preenchida iterativamente a partir dos casos base (bottom-up); cada subproblema é resolvido uma única vez.
- A reconstrução parte de `T[n][m]` e volta até `T[0][0]`: diagonal = linha comum, subir = linha removida (`-`), esquerda = linha adicionada (`+`).
- Complexidade: O(n·m) de tempo e memória.
- Dentro de cada bloco alterado, um segundo alinhamento (também por PD) pareia linhas parecidas, como `taxa = 0.1` com `taxa = 0.15`, só para definir a **ordem de exibição**. O conjunto de linhas `+`, `-` e comuns é definido exclusivamente pela LCS. É isso que faz a saída bater com o exemplo do enunciado.

## Fase 2 — Agendamento CI/CD (Algoritmo Guloso)

- Ordena os pipelines pelo horário de término (desempate por id) e percorre a lista uma vez, escolhendo cada pipeline cujo início seja `>=` ao término do último escolhido. Pipelines encostados (um começa exatamente quando o outro termina) são compatíveis.
- Complexidade: O(n log n) pela ordenação mais O(n) pela seleção.
- Por que é ótimo: o pipeline que termina primeiro deixa o servidor livre o mais cedo possível. Qualquer agenda ótima pode trocar a sua primeira atividade por ele sem perder atividades (argumento de troca), e o mesmo raciocínio vale para o restante.

### Formato do CSV

```
id,desenvolvedor,inicio,fim
1,João,08:00,08:30
```

Linhas vazias e linhas iniciadas por `#` são ignoradas. Limitações: os horários ficam dentro de um mesmo dia (não cruzam a meia-noite), os ids devem ser únicos e não há suporte a aspas (o nome não pode conter vírgula).
