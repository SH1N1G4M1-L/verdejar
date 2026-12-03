// Grava o segredo do agente em /var/jenkins_home/agent-secret.txt para o setup.ps1 ler.
// O no "agent" e criado pelo CasC; esperamos por ele em segundo plano para nao travar o start.
import jenkins.model.Jenkins

def arquivo = new File(Jenkins.get().rootDir, 'agent-secret.txt')

Thread.start {
    for (int tentativa = 0; tentativa < 120; tentativa++) {
        try {
            def computer = Jenkins.get().getComputer('agent')
            if (computer != null) {
                def mac = computer.getJnlpMac()
                if (mac) {
                    arquivo.text = mac
                    return
                }
            }
        } catch (Throwable t) {
            // segue tentando enquanto o Jenkins termina de iniciar
        }
        Thread.sleep(1000)
    }
}
