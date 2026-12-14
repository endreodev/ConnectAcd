---
name: Bug
about: Algo não funciona como deveria
title: "[BUG] "
labels: bug
---

## Problema
<!-- O que está errado, em uma ou duas frases, do ponto de vista de quem usa o app. -->

## Como reproduzir
1.
2.
3.

**Aparelho / Android / versão do app:**

## Comportamento esperado
<!-- O que deveria acontecer. -->

## Causa (análise técnica)
<!-- Por que acontece. Cite arquivo e linha: `lib/...dart:123`. -->

## Solução proposta
<!-- O que será mudado e por quê. -->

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
- [ ] Teste automatizado que falha sem a correção e passa com ela
- [ ] `flutter analyze` e `flutter test` sem erros
- [ ] `docs/TDD.md` e/ou `README.md` atualizados
- [ ] Merge na `release` e app DEV gerado
- [ ] Testado e **aprovado** no app DEV
- [ ] Merge `release` → `main` (produção)
