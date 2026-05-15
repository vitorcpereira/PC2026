class ArenaScreen {

    ConnectionManager connection;
    ArrayList<PlayerState> players = new ArrayList<PlayerState>();
    ArrayList<GameObject> objects = new ArrayList<GameObject>();
    boolean recebendoEstado = false;  // flag para saber se estamos a receber um bloco GAME_STATE
    String localUser = "";
    boolean leftPressed = false;
    boolean rightPressed = false;
    boolean forwardPressed = false;


    ArenaScreen(ConnectionManager conn) {
        this.connection = conn;
    }


    void setLocalUser(String user) {
        localUser = user;
    }


    void draw() {
        background(255);   // Fundo Branco
        drawGrid();        // Grelha Cinzenta
        drawArenaBorder(); // Limites da Arena
        drawObjects();
        drawPlayers();
        sendInputs();      // Enviar input ao servidoe a cada frame
        
        // UI
        textAlign(LEFT);
        fill(100);
        textSize(12);
        text("Arena: " + localUser, 50, 35); // aparecer nome arena + nome do jogador
    }


    // Processa mensagens de estado do servidor
    void handleNetworkMessage(String msg) {

        if (msg.trim().equals("GAME_STATE")) {
            recebendoEstado = true;
            players.clear();
            objects.clear();
        }

        else if (msg.trim().equals("END_STATE")) {
            recebendoEstado = false;
        }

        else if (recebendoEstado) {

            // Jogador: PLAYES user x y angle mass
            if (msg.startsWith("PLAYER ")) {
                String[] parts = msg.trim().split("\\s+");
                if (parts.length == 6) {
                    players.add(new PlayerState(parts[1], Float.parseFloat(parts[2]), 
                                Float.parseFloat(parts[3]), Float.parseFloat(parts[4]), 
                                Float.parseFloat(parts[5])));
                }
            }

            // Objetos (food/poison): x y size
            else if (msg.startsWith("OBJECT ")) {
                String[] parts = msg.trim().split("\\s+");
                if (parts.length == 5) {
                    objects.add(new GameObject(parts[1], Float.parseFloat(parts[2]), 
                                Float.parseFloat(parts[3]), Float.parseFloat(parts[4])));
                }
            }
        }
    }


    void drawGrid() {
        stroke(235);     // cinzento claro para a grelha
        strokeWeight(1);

        // Grelha dentro dos limites da arena
        for (int gx = 40; gx <= width - 40; gx += 30) {
            line(gx, 40, gx, height - 40);
        }
        for (int gy = 40; gy <= height - 40; gy += 30) {
            line(40, gy, width - 40, gy);
        }
    }


    void drawArenaBorder() {
        stroke(180);    // cinzento escuro para a borda
        strokeWeight(2);
        noFill();
        rect(40, 40, width - 80, height - 80);
    }


    void drawPlayers() {
        for (PlayerState p : players) {

            // 1. Definir a cor (Azul para o cliente, Vermelho para adversários)
            int teamColor;
            if (p.user.equals(localUser)) {
                teamColor = color(0, 150, 255); // Azul
            } else {
                teamColor = color(255, 50, 50);  // Vermelho
            }

            // 2. Desenhar o corpo (bola Preta)
            fill(0);
            stroke(teamColor);
            strokeWeight(3);
            float diameter = sqrt(p.mass) * 4;
            ellipse(p.x, p.y, diameter, diameter);

            // 3. Desenhar a seta de direção (da cor da borda (se é o jogador, fica azul; se é adversário, fica vermelha))
            pushMatrix();
            translate(p.x, p.y);
            rotate(p.angle);
            
            stroke(teamColor);
            fill(teamColor);
            strokeWeight(3);
            
            // Comprimento da seta (um pouco maior que o raio)
            float arrowLen = (diameter / 2) + 15; 
            line(0, 0, arrowLen, 0);
            
            // Ponta da seta (Triângulo)
            pushMatrix();
            translate(arrowLen, 0);
            triangle(0, -6, 0, 6, 10, 0); 
            popMatrix();
            
            popMatrix();

            // 4. Desenhar nome do jogador em cima dele
            fill(teamColor);
            textAlign(CENTER);
            textSize(14);
            text(p.user, p.x, p.y - (diameter/2) - 10);
        }
    }

    void drawObjects() {
        for (GameObject obj : objects) {

            // Food: verde
            if (obj.type.equals("food")) fill(0, 220, 100);

            // Posion: vermelha
            else if (obj.type.equals("poison")) fill(255, 50, 50);
            else fill(200);
            noStroke();

            float diameter = sqrt(obj.mass) * 4;  // tamanho proporcional à massa

            ellipse(obj.x, obj.y, diameter, diameter);
        }
    }


    // Enviar inputs do jogador ao servidor
    void sendInputs() {
        if (leftPressed) {
            connection.send("INPUT " + localUser + " LEFT");
        }
        if (rightPressed) {
            connection.send("INPUT " + localUser + " RIGHT");
        }
        if (forwardPressed) {
            connection.send("INPUT " + localUser + " FORWARD");
        }
    }


    // Representação local de um jogador
    class PlayerState {
        String user;
        float x, y, angle, mass;
        PlayerState(String user, float x, float y, float angle, float mass) {
            this.user = user; this.x = x; this.y = y; this.angle = angle; this.mass = mass;
        }
    }

    // Representação local de um objeto
    class GameObject {
        String type;
        float x, y, mass;
        GameObject(String type, float x, float y, float mass) {
            this.type = type; this.x = x; this.y = y; this.mass = mass;
        }
    }
}