# Prepara o ambiente do projeto no Windows. Pode ser executado mais de uma vez.
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

function Passo($t) { Write-Host "`n==> $t" -ForegroundColor Green }
function Conferir($m) { if ($LASTEXITCODE -ne 0) { throw $m } }

function Testar($comando) {
    $ErrorActionPreference = 'Continue'
    & $comando *> $null
    return ($LASTEXITCODE -eq 0)
}

function Salvar-Env($dados) {
    $linhas = $dados.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }
    [IO.File]::WriteAllLines("$PSScriptRoot\.env", [string[]]$linhas)
}

function Nova-Senha { "Vj!9a" + [guid]::NewGuid().ToString('N').Substring(0, 16) }

function Perguntar($chave, $texto, [switch]$Secreto) {
    if ($cfg[$chave]) { return }
    do {
        if ($Secreto) {
            $s = Read-Host $texto -AsSecureString
            $v = (New-Object Net.NetworkCredential('', $s)).Password
        } else {
            $v = Read-Host $texto
        }
    } while (-not $v.Trim())
    $cfg[$chave] = $v.Trim()
    Salvar-Env $cfg
}

function Cabecalho($senha) {
    @{ Authorization = 'Basic ' + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("admin:$senha")) }
}

Passo "Conferindo programas"
foreach ($p in 'git', 'docker') {
    if (-not (Get-Command $p -ErrorAction SilentlyContinue)) {
        $id = @{ git = 'Git.Git'; docker = 'Docker.DockerDesktop' }[$p]
        Write-Host "$p nao encontrado. Instale com:  winget install -e --id $id" -ForegroundColor Yellow
        Write-Host "Depois reinicie o computador (se pedido) e rode este script de novo."
        exit 1
    }
}
if (-not (Testar { docker info })) { throw "O Docker nao esta respondendo. Abra o Docker Desktop, espere iniciar e rode novamente." }

Passo "Configuracao (as respostas ficam no arquivo .env, que NAO vai para o GitHub)"
$cfg = [ordered]@{}
if (Test-Path .env) {
    Get-Content .env | Where-Object { $_ -match '=' } | ForEach-Object {
        $k, $v = $_ -split '=', 2
        $cfg[$k] = $v
    }
}
if (-not $cfg['JENKINS_ADMIN_PASSWORD']) { $cfg['JENKINS_ADMIN_PASSWORD'] = Nova-Senha }
if (-not $cfg['SONAR_PASSWORD'])         { $cfg['SONAR_PASSWORD'] = Nova-Senha }
$porta = if ($cfg['JENKINS_PORT']) { $cfg['JENKINS_PORT'] } else { '8080' }
Perguntar 'REPO_URL' 'URL do repositorio GitHub (ex.: https://github.com/usuario/verdejar.git)'
Perguntar 'CLOUDFLARE_ACCOUNT_ID' 'Account ID do Cloudflare'
Perguntar 'CLOUDFLARE_API_TOKEN' 'API Token do Cloudflare (nao aparece na tela)' -Secreto

$tfvars = "$PSScriptRoot\terraform\projeto.auto.tfvars"
if (-not (Test-Path $tfvars)) {
    do { $nome = Read-Host 'Nome do site no Cloudflare (minusculas, numeros e hifen; ex.: verdejar-ana-joao)' }
    while ($nome -cnotmatch '^[a-z0-9][a-z0-9-]{1,50}[a-z0-9]$')
    [IO.File]::WriteAllText($tfvars, "project_name = `"$nome`"`n")
}

Passo "Preparando o Git"
if (-not (Test-Path .git)) { git init -b main; Conferir "Falha no git init" }
if (-not (git config user.name))  { git config user.name  (Read-Host 'Seu nome para os commits') }
if (-not (git config user.email)) { git config user.email (Read-Host 'Seu e-mail do GitHub') }
if (-not (Testar { git rev-parse --verify -q HEAD })) {
    git add -A
    git commit -m "Cria site, pipeline, ambiente Docker e Terraform"
    Conferir "Falha no commit"
}
if (-not (git remote)) { git remote add origin $cfg['REPO_URL'] }
git push -u origin main
Conferir "Falha no push. Confira se o repositorio existe, esta vazio e se voce fez login no GitHub."

Passo "Subindo o SonarQube (a primeira vez demora)"
docker compose up -d sonarqube
Conferir "Falha ao subir o SonarQube"
$sonar = 'http://localhost:9000'
$pronto = $false
foreach ($i in 1..90) {
    try { if ((Invoke-RestMethod "$sonar/api/system/status").status -eq 'UP') { $pronto = $true; break } } catch {}
    Start-Sleep 5
}
if (-not $pronto) { throw "SonarQube nao iniciou. Veja: docker compose logs sonarqube" }

Passo "Configurando o SonarQube"
$sonarPronto = $false
try {
    $sonarPronto = (Invoke-RestMethod "$sonar/api/authentication/validate" -Headers (Cabecalho $cfg['SONAR_PASSWORD'])).valid
} catch {}
if (-not $sonarPronto) {
    try {
        $adminOk = (Invoke-RestMethod "$sonar/api/authentication/validate" -Headers (Cabecalho 'admin')).valid
        if ($adminOk) {
            Invoke-RestMethod -Method Post "$sonar/api/users/change_password" -Headers (Cabecalho 'admin') `
                -Body @{ login = 'admin'; previousPassword = 'admin'; password = $cfg['SONAR_PASSWORD'] } | Out-Null
            $sonarPronto = $true
        }
    } catch {}
}
if (-not $sonarPronto) {
    Write-Host "Nao consegui configurar o SonarQube automaticamente (muda conforme a versao)." -ForegroundColor Yellow
    Write-Host "Abra http://localhost:9000, entre com admin/admin, defina a senha e crie um token em My Account > Security." -ForegroundColor Yellow
    $cfg['SONAR_PASSWORD'] = $null
    Perguntar 'SONAR_PASSWORD' 'Nova senha do admin do SonarQube' -Secreto
    $cfg['SONAR_TOKEN'] = $null
    Perguntar 'SONAR_TOKEN' 'Cole aqui o token do SonarQube' -Secreto
    Write-Host "Crie o webhook: Administration > Configuration > Webhooks, nome jenkins, URL http://jenkins:8080/sonarqube-webhook/" -ForegroundColor Yellow
}
if ($sonarPronto) {
    try {
        $auth = Cabecalho $cfg['SONAR_PASSWORD']
        if (-not $cfg['SONAR_TOKEN']) {
            $r = Invoke-RestMethod -Method Post "$sonar/api/user_tokens/generate" -Headers $auth `
                -Body @{ name = "jenkins-$(Get-Date -Format yyyyMMddHHmmss)" }
            $cfg['SONAR_TOKEN'] = $r.token
            Salvar-Env $cfg
        }
        $hooks = (Invoke-RestMethod "$sonar/api/webhooks/list" -Headers $auth).webhooks
        if (-not ($hooks | Where-Object { $_.name -eq 'jenkins' })) {
            Invoke-RestMethod -Method Post "$sonar/api/webhooks/create" -Headers $auth `
                -Body @{ name = 'jenkins'; url = 'http://jenkins:8080/sonarqube-webhook/' } | Out-Null
        }
    } catch {
        Write-Host "Falhou a criacao automatica do token/webhook: $($_.Exception.Message)" -ForegroundColor Yellow
        if (-not $cfg['SONAR_TOKEN']) {
            Perguntar 'SONAR_TOKEN' 'Cole aqui um token criado em My Account > Security no SonarQube' -Secreto
        }
        Write-Host "Confira o webhook: Administration > Configuration > Webhooks, nome jenkins, URL http://jenkins:8080/sonarqube-webhook/" -ForegroundColor Yellow
    }
}

Passo "Construindo e subindo o Jenkins"
docker compose up -d --build jenkins
Conferir "Falha ao subir o Jenkins"
$segredo = $null
foreach ($i in 1..60) {
    Start-Sleep 5
    try {
        Invoke-WebRequest "http://localhost:$porta/login" -UseBasicParsing | Out-Null
        $segredo = docker compose exec -T jenkins cat /var/jenkins_home/agent-secret.txt
        if ($LASTEXITCODE -eq 0 -and $segredo) { break }
    } catch {}
}
if (-not "$segredo".Trim()) {
    throw "Nao consegui obter o segredo do agente. Veja: docker compose logs jenkins. Se o Jenkins abrir em http://localhost:8080, copie o segredo em Manage Jenkins > Nodes > agent e rode o script de novo."
}
$cfg['AGENT_SECRET'] = "$segredo".Trim()
Salvar-Env $cfg

Passo "Construindo e subindo o agente"
docker compose up -d --build agent
Conferir "Falha ao subir o agente"
$online = $false
foreach ($i in 1..24) {
    Start-Sleep 5
    $logAgente = "$(docker compose logs --tail 100 agent 2>&1)"
    if ($logAgente -match 'Remoting connection established|Connected') { $online = $true; break }
}
if (-not $online) { Write-Host "O agente ainda nao apareceu como conectado. Se ele ficar offline, veja: docker compose logs agent" -ForegroundColor Yellow }
docker compose ps

Passo "Pronto"
Write-Host "Jenkins:   http://localhost:$porta   usuario: admin"
Write-Host "SonarQube: http://localhost:9000   usuario: admin"
Write-Host "As senhas estao no arquivo .env (JENKINS_ADMIN_PASSWORD e SONAR_PASSWORD)."
Write-Host "Proximo passo: abra o GUIA.md na parte 4."
