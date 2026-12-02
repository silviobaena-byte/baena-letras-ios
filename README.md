# Baena Letras — protótipo nativo iOS 0.1

Projeto SwiftUI com busca no LRCLIB, seleção de versão, relógio manual, compensação e extensão ActivityKit/WidgetKit para experimentar Atividades ao Vivo no CarPlay (iOS 26+).

## Estado real

Código preparado e estrutura verificada. NÃO compilado neste ambiente Linux, que não tem Xcode nem Swift. O primeiro workflow do Codemagic deve confirmar compilação. Não é um IPA instalável nem um produto pronto. CarPlay não testado.

O cronômetro acompanha somente o app. NÃO lê o YouTube Music. Ao ir para segundo plano, o protótipo pausa e publica esse estado: um timer local não garante execução contínua com o iPhone bloqueado. Nenhum áudio silencioso ou modo de background artificial foi incluído. A sincronização em segundo plano precisa de pesquisa adicional; a atividade serve primeiro para validar exibição.

A extensão oferece uma Atividade ao Vivo, não um ícone de aplicativo de música nem um widget estático de busca no CarPlay. O iOS controla sua apresentação, frequência e duração. Use o teste com o veículo parado.

## Windows: primeira compilação sem conta Apple Developer

1. Extraia o ZIP.
2. Crie um repositório privado em https://github.com/new, chamado baena-letras-ios.
3. Use o envio de arquivos no navegador. Envie o CONTEÚDO da pasta BaenaLetras-iOS para a raiz do repositório, preservando App, Shared, Widget e Tests.
4. Confirme que codemagic.yaml e project.yml estão na raiz, não dentro de outra pasta.
5. Entre em https://codemagic.io/ e conecte sua própria conta GitHub.
6. Adicione o repositório. Use a configuração codemagic.yaml e selecione ios-check.
7. Antes de iniciar, confira a disponibilidade de minutos e o preço apresentado pelo serviço. Não é necessário cadastrar certificados Apple para este workflow.
8. Inicie o build e confira os logs. O workflow gera o projeto Xcode, executa testes do parser e compila para o simulador, sem assinatura.

Se aparecer erro, compartilhe o trecho do log nesta conversa. Não envie senhas, certificados, chaves API ou códigos de autenticação.

## O que este workflow entrega

Um .app para simulador, que NÃO instala em iPhone. A primeira fase não publica na App Store nem TestFlight. Uma compilação aprovada valida parte do projeto, sem comprovar funcionamento no CarPlay.

## Depois: instalação no iPhone

Para seguir por TestFlight, será necessário configurar Apple Developer Program, App Store Connect, dois identificadores de bundle (app e extensão), certificados e perfis. Os exemplos atuais são com.baena.prototype.BaenaLetras e com.baena.prototype.BaenaLetras.widget; substitua ambos por identificadores próprios antes de assinar.

As credenciais devem ser inseridas diretamente nos campos seguros do Codemagic, nunca no repositório. Um workflow assinado será configurado quando essas informações estiverem disponíveis. Não assine nem publique este protótipo como produto final sem validar requisitos e recursos de distribuição (incluindo ícone).

## Teste no aparelho depois de instalar

1. Busque It's My Turn / Diana Ross e escolha pela duração.
2. Inicie o áudio no YouTube Music e volte ao Baena Letras.
3. Inicie a letra e ajuste a compensação.
4. Toque em Iniciar Atividade ao Vivo / testar CarPlay.
5. Com o app aberto no iPhone, observe a exibição da atividade na central.
6. Bloqueie ou deixe o app: o teste deve informar que está pausado, não fingir sincronização contínua.
7. Encerre a atividade pelo app.

Trocar de faixa remove a atividade antiga. Inicie outra para o novo título. Sem login Spotify ou YouTube. Título e artista da busca são enviados ao LRCLIB; nenhum servidor próprio recebe dados. Letras completas não estão incluídas no ZIP.

## Fontes técnicas

- https://developer.apple.com/carplay/
- https://developer.apple.com/documentation/activitykit/displaying-live-data-with-live-activities
- https://developer.apple.com/documentation/uikit/about-the-background-execution-sequence
- https://lrclib.net/docs
- https://docs.codemagic.io/yaml-quick-start/first-signed-build/
- https://github.com/yonaskolb/XcodeGen/blob/master/Docs/ProjectSpec.md
