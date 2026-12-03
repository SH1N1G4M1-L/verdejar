# Guia passo a passo (Windows)

## 1. Instalar (PowerShell)
    winget install -e --id Git.Git
    winget install -e --id Docker.DockerDesktop
Reinicie, abra o Docker Desktop e espere ficar em execução. Recomendado: 8 GB de RAM ou mais.

## 2. Contas
1. GitHub: crie um repositório **público e vazio** (sem README) chamado `verdejar`. Em Settings > Collaborators, convide o colega.
2. Cloudflare: crie a conta. Copie o **Account ID** (painel da conta).
3. Em My Profile > API Tokens > Create Token > Custom token, dê a permissão **Account > Cloudflare Pages > Edit**.
Nunca coloque o token em chat, print ou commit.

## 3. Rodar o script (na pasta do projeto)
    powershell -ExecutionPolicy Bypass -File .\setup.ps1
Ele faz o primeiro commit e o push, sobe os contêineres e configura SonarQube, Jenkins, agente e job.

## 4. Primeira execução
1. Entre em http://localhost:8080 (senha no .env). Em Manage Jenkins > Nodes, o `agent` deve estar online.
   Se a porta 8080 estiver ocupada na sua máquina, defina `JENKINS_PORT` no .env (ex.: 8081) e use essa porta.
2. Abra `verdejar-pipeline` > Build Now.
3. Na etapa de Terraform, leia o plano (esperado na primeira vez: 1 to add). **Capture a tela.**
4. Passe o mouse na etapa Aprovacao (ou abra o Console Output) e clique em Aprovar.
5. Abra o endereço exibido no fim do log. Teste todas as páginas e links.
6. Em http://localhost:9000, capture a análise e o Quality Gate.

## 5. Quadro de tarefas
No GitHub: aba Projects > New project > Board. Colunas: A fazer, Em andamento, Concluído.
Use as tarefas de docs/QUADRO.md e atribua responsáveis.

## 6. Branch e Pull Request (feito pelo COLEGA, no computador dele ou pelo site do GitHub)
    git clone URL_DO_REPOSITORIO
    cd verdejar
    git switch -c feature/pagina-contato
Criar `site/contato.html` (copie servicos.html e altere título e conteúdo; use um e-mail fictício
como contato@example.com) e adicionar o link "Contato" no menu das três páginas.

    git add site
    git commit -m "Adiciona pagina de contato e link no menu"
    git push -u origin feature/pagina-contato
No GitHub: abrir o Pull Request. O outro integrante revisa e **escreve um comentário** pedindo um ajuste.
O autor faz o ajuste, commit e push; o revisor aprova; fazer o Merge. Capture a conversa.
Rode o Build Now novamente. O plano deve mostrar **No changes** (boa evidência). Teste o site.

## 7. Falha proposital
Em site/index.html, logo abaixo do <h1>, adicione:
    <img src="folha.png">
Depois:
    git add site/index.html
    git commit -m "Teste de laboratorio: imagem sem alt"
    git push
Build Now. Deve falhar em **Validar HTML**, regra `alt-require`. Capture o log e as etapas
seguintes não executadas (a publicação não ocorreu).
Correção: **remova a linha** (a imagem não existe).
    git add site/index.html
    git commit -m "Corrige HTML: remove imagem sem alt"
    git push
Build Now, aprove, teste o site e capture a execução verde.
Se a sua branch main exigir PR, faça esses passos por PR também.

## 8. Entrega
Preencha README.md e docs/REGISTRO-FALHA.md. Revise as capturas para não mostrar tokens ou o .env.

## Comandos úteis
    docker compose ps
    docker compose logs -f jenkins
    docker compose stop
    docker compose up -d
Mudou o .env (ex.: token novo)?  docker compose up -d --force-recreate jenkins
