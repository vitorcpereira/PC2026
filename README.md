# PC_grupo01

## Projeto

O projeto consiste num jogo multijogador em tempo real, com uma dinâmica de sobrevivência em arena. O sistema é composto por uma aplicação cliente com interface gráfica escrita em Java e um servidor escrito em Erlang. O servidor é responsável por toda a simulação do ambiente, enquanto o cliente reflete essas atualizações.

**Como funciona a arena:**
* **O Avatar:** Cada jogador movimenta-se num espaço 2D. Os avatares dos jogadores são círculos pretos. O tamanho do círculo varia e a sua área é proporcional à massa do jogador. A circunferência do nosso próprio avatar será azul, e a dos adversários será vermelha. Os jogadores têm uma direção para onde estão voltados, que é sinalizada graficamente.
* **O Ambiente:** O espaço é 2D, retangular, vazio, limitado nos quatro lados e todo visível no ecrã. Contém dois tipos de objetos geométricos em forma de círculo de tamanho fixo: os objetos comestíveis são verdes e os objetos venenosos são vermelhos.
* **A Caçada (Capturas e Colisões):** Se o avatar se sobrepuser a um objeto venenoso, o objeto desaparece e o jogador é penalizado, subtraindo-se a massa do objeto à do jogador. As restantes colisões são ignoradas. Se o jogador se sobrepuser completamente a um avatar de tamanho menor, captura-o. Se capturar um objeto verde, ganha a massa total deste; se capturar outro jogador, rouba um quarto da massa dele. Um jogador capturado reaparece noutra posição aleatória.
* **O Objetivo:** A pontuação de cada jogador é o número de capturas de outros jogadores desde o início da partida. Cada partida demora exatamente dois minutos, e ganha o jogador que no fim tiver a maior pontuação.

[Em outras palavras, agar.io]

## Tarefa 1: Gestão de Contas (Registo, Login e Cancelamento)

**Descrição:**
O sistema precisa de gerir o acesso dos jogadores. O utilizador deve poder registar-se fornecendo um username e uma password. Para entrar no jogo, o jogador tem de ser autenticado pelo servidor. Deve ser possível ao utilizador cancelar o seu registo.

### Servidor (Erlang)
O servidor é responsável por guardar as credenciais em memória e validar os acessos.
* **Ficheiros:** `auth_manager.erl`
* **Armazenamento:** Definir a estrutura de dados para guardar os utilizadores em memória (sugestão: usar um `map` no estado do processo ou uma tabela `ETS`).
* **Implementar função de Registo:** Recebe o username e a password, verifica se já existe, guarda os dados e devolve confirmação.
* **Implementar função de Login:** Verifica se as credenciais recebidas coincidem com as que estão armazenadas.
* **Implementar função de Cancelamento:** Remove as credenciais do sistema, apagando efetivamente a conta.
* **Processamento TCP:** Garantir que o processo responsável por aceitar as conexões dos clientes reencaminha estes pedidos específicos para o gestor de contas.

### Cliente (Java/Processing)
O cliente apresenta a interface e envia as ações do utilizador para o servidor via sockets TCP.
* **Ficheiros:** `LoginScreen.pde` para a interface e `ConnectionManager.pde` (ou classe Java separada) para a rede.
* **Interface Gráfica (UI):** Criar um ecrã inicial com caixas de texto para a inserção do username e da password.
* **Botões UI:** Criar elementos clicáveis na interface para "Login", "Registar" e "Apagar Conta".
* **Comunicação por Sockets TCP:** Estabelecer a ligação ao servidor e criar um protocolo simples de mensagens (exemplo: formatar o pedido como a string `REGISTER|nome|pass`).
* **Gestão de Feedback:** Ficar à escuta da resposta do servidor ( sucesso ou erro) e apresentar uma mensagem de erro na interface ou transitar para o ecrã seguinte caso o login seja bem-sucedido.

## Tarefa 2: Matchmaking, Fila de Espera e Top de Pontuações

**Descrição:**
Após o login, o jogador entra numa fila de espera (lobby). O sistema deve arrancar uma partida apenas quando houver um mínimo de 3 e um máximo de 4 jogadores na fila. O servidor deve permitir até 4 partidas a decorrer em simultâneo. Enquanto esperam, deverá ser mostrado aos jogadores o top das pontuações globais.

### Servidor (Erlang)
O servidor atua como um gestor de tráfego, organizando a fila de espera e gerindo o limite de partidas simultâneas.
* **Ficheiros:** `lobby_manager.erl` (gere a fila e o Top) e `game_manager.erl` (gere a criação e contagem das partidas).
* **Armazenamento de Estado:** Manter uma lista (fila) com os jogadores à espera, uma variável com o número de partidas a decorrer (máximo 4), e uma estrutura (ex: tabela `ETS`) com o top de pontuações de jogadores que ganharam partidas anteriores.
* **Implementar função `join_queue`:** Adiciona um jogador recém-autenticado à lista de espera.
* **Implementar função `try_start_match`:** Verifica se há jogadores suficientes (3 ou 4) e se o limite de partidas (4) não foi atingido. Se as condições se reunirem, retira os jogadores da fila e lança um novo processo de partida.
* **Implementar função `get_top_scores`:** Devolve as pontuações mais altas guardadas desde que o servidor arrancou.

### Cliente (Java/Processing)
O cliente precisa de manter o utilizador informado de que está numa sala de espera e mostrar-lhe as pontuações enquanto aguarda.
* **Ficheiros:** `LobbyScreen.pde`.
* **Interface Gráfica (UI) - Espera:** Desenhar um ecrã com uma mensagem indicando o estado atual (ex: "À espera de adversários (1/3)...").
* **Interface Gráfica (UI) - Top:** Desenhar uma lista ou tabela no ecrã com o top de pontuações globais recebidas do servidor.
* **Comunicação por Sockets TCP:** Enviar o pedido para jogar (ex: comando `JOIN_QUEUE`).
* **Atualização do Ecrã:** Ficar à escuta de atualizações contínuas do servidor com o top de pontuações para refrescar a UI.
* **Transição de Ecrã:** Ficar à escuta do comando de arranque (`START_MATCH`) enviado pelo servidor. Quando recebido, fechar o ecrã do Lobby e abrir o ecrã principal da Arena 2D.

## Tarefa 3: A Arena 2D, Físicas e Regras do Jogo (A Partida)

**Descrição:**
Simulação principal efetuada pelo servidor. Decorre num espaço 2D fechado onde os avatares (círculos) interagem. Os jogadores controlam a aceleração angular e linear do seu avatar. O servidor deve calcular as físicas (massa, limites, inércia) e processar as colisões e capturas.

### Servidor (Erlang)
O servidor é o motor e árbitro do jogo. O cliente não calcula físicas, apenas as exibe.
* **Ficheiros:** `match_room.erl` (um processo dedicado para cada partida instanciada, com um estado que guarda posições, massas, ângulos e velocidades).
* **Ciclo de Simulação:** Implementar um ciclo contínuo que atualiza o estado do jogo e envia a "fotografia" do mapa aos clientes.
* **Gerar o Mapa:** Povoar o espaço inicialmente com objetos verdes (comestíveis) e vermelhos (venenosos) em posições e tamanhos aleatórios. Garantir que há sempre pelo menos um objeto comestível menor que o jogador mais pequeno.
* **Movimentação:** Processar os inputs recebidos dos clientes (esquerda, direita, frente) para provocar aceleração enquanto são premidas. As teclas direcionais causam aceleração angular, e a frente causa aceleração linear na direção voltada. Aceleração baseada na força e torque, inversamente proporcional à massa.
* **Limites:** Garantir que quando um jogador atinge a fronteira do mapa, é impedido de sair, mas mantém a componente da velocidade tangencial à fronteira.
* **Colisões (Objetos Venenosos):** Detetar sobreposições entre jogadores e objetos vermelhos. O objeto desaparece e o jogador perde a massa correspondente. Ignorar as restantes colisões.
* **Capturas:** Detetar se um jogador se sobrepõe completamente a outro avatar de tamanho menor. 
    * Se capturar um objeto verde: o jogador ganha a massa total do objeto.
    * Se capturar outro jogador: ganha 1/4 da massa dele; o jogador capturado reaparece noutra posição aleatória.
    * Atualizar a pontuação (+1 captura).
* **Repovoamento:** Fazer aparecer novos objetos em posições aleatórias à medida que os antigos vão sendo capturados.

### Cliente (Java/Processing)
O cliente passa a ser um recetor de posições e enviador de teclas premidas.
* **Ficheiros:** `ArenaScreen.pde`.
* **Input do Teclado:** Ficar à escuta das 3 teclas (esquerda, direita, frente). Enviar o estado destas teclas continuamente para o servidor.
* **Desenho da Arena:** Desenhar o ecrã retangular com os limites nos quatro lados.
* **Renderização de Avatares:** Ler o estado enviado pelo servidor e desenhar:
    * Jogadores: Círculos pretos, com área proporcional à massa.
    * Borda dos Jogadores: Azul para o próprio jogador, vermelha para os adversários.
    * Ângulo: Sinalizar graficamente a direção para a qual o jogador está voltado.
    * Objetos: Círculos verdes para comestíveis, vermelhos para venenosos.

## Tarefa 4: Fim de Partida e Apuramento de Resultados

**Descrição:**
Cada partida tem um tempo limite exato de 2 minutos. No final desse tempo, a simulação para, o vencedor é apurado com base no número de capturas e o top global do servidor é atualizado.

### Servidor (Erlang)
O processo da partida tem de ter um temporizador e saber como terminar de forma limpa, atualizando o sistema principal.
* **Temporizador:** Implementar um mecanismo de timeout no processo da partida que dispara ao fim de 2 minutos exatos.
* **Apuramento do Vencedor:** Quando o tempo terminar, parar a simulação e verificar qual o jogador com maior pontuação (capturas).
* **Gestão de Empates:** Caso haja empate no primeiro lugar, a partida é ignorada para efeitos de top de pontuações.
* **Atualização do Top:** Se houver um vencedor claro, enviar a pontuação deste para o processo central (ex: `lobby_manager`) para atualizar o top global.
* **Limpeza:** Enviar uma mensagem final aos clientes a informar quem ganhou e terminar o processo da partida, libertando espaço para novas sessões.

### Cliente (Java/Processing)
O cliente deve mostrar o resultado e fazer o utilizador regressar em segurança à sala de espera.
* **Ficheiros:** `GameOverScreen.pde` (ou um pop-up na Arena).
* **Fim de Jogo:** Ficar à escuta da notificação do servidor a informar que a partida terminou.
* **Interface Gráfica (UI):** Mostrar um ecrã de fim de jogo que indique a conclusão da partida e o nome do vencedor.
* **Retorno ao Lobby:** Adicionar um botão de regresso ou realizar uma transição automática de volta para o `LobbyScreen.pde`.

