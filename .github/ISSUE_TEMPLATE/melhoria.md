---
name: Melhoria
about: Nova funcionalidade, mudança de comportamento ou ajuste de processo
title: "[MELHORIA] "
labels: enhancement
---

## Objetivo
<!-- O que se quer e para quem, em uma ou duas frases. -->

## Situação atual
<!-- Como funciona hoje e qual o problema disso. -->

## Solução proposta
<!-- O que será feito e por quê. Alternativas descartadas, se houver. -->

## Arquivos afetados
- `caminho/arquivo`

## Critérios de aceite
- [ ]
- [ ]

## Plano de testes
**Automatizados** (arquivo em `test/`):
- [ ]

**Manuais no app DEV** (o que você deve conferir no coletor):
- [ ]

## Riscos e impacto
<!-- O que pode quebrar; telas, fluxos ou servidores afetados. -->

## Checklist de entrega
- [ ] Branch `issue/<número>-<resumo>` criada a partir da `release`
- [ ] Testes automatizados cobrindo o comportamento novo
- [ ] `flutter analyze` e `flutter test` sem erros
- [ ] `docs/TDD.md` e/ou `README.md` atualizados
- [ ] Merge na `release` e app DEV gerado
- [ ] Testado e **aprovado** no app DEV
- [ ] Merge `release` → `main` (produção)
