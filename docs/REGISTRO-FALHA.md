# Registro da falha (máximo 1 página)
- Integrantes: Vinícius (SH1N1G4M1-L) e PREENCHER nome do colega
- Problema provocado: na home, foi adicionada a tag `<img src="folha.png">` sem o atributo `alt`.
- Etapa que falhou e mensagem do log (copiar o texto real):

```
[Pipeline] stage
[Pipeline] { (Validar HTML)
[Pipeline] sh
+ htmlhint --config .htmlhintrc site/**/*.html
   <img src="folha.png">
   ^ An alt attribute must be present on <img> elements. (alt-require)
Scanned 3 files, found 1 errors in 1 files (19 ms)
ERROR: script returned exit code 1
Finished: FAILURE
```

- Como confirmamos que não houve publicação: a pipeline parou na etapa `Validar HTML`,
  antes de SonarQube, Terraform e Wrangler; o site continuou exibindo a versão anterior
  (https://verdejar-vinicius.pages.dev sem a imagem).
- Correção (link do commit): https://github.com/SH1N1G4M1-L/verdejar/commit/2be1ea7
  (remoção da tag `<img>` sem `alt`).
- Resultado após a correção: build #6 passou por `Validar HTML`, SonarQube/Quality Gate e
  Terraform (No changes); após aprovação, publicou com sucesso.
- Aprendizado da dupla: a validação automática no começo do pipeline barra erro simples de
  acessibilidade antes de chegar à produção; o log aponta a linha e a regra (`alt-require`),
  e a correção em um novo commit leva ao build verde sem mexer na infraestrutura.
