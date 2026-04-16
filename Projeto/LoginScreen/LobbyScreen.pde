class LobbyScreen {

  ConnectionManager connection;
  String statusMessage = "A aguardar o servidor...";
  String topScores = "A carregar top scores...";

  LobbyScreen(ConnectionManager conn) {
    this.connection = conn;
  }

  void draw() {
    // Fundo
    background(30, 35, 45);

    // Titulo
    fill(255);
    textAlign(CENTER);
    textSize(32);
    text("ARENA SURVIVAL", width/2, 60);
    
    // Subtitulo
    textSize(18);
    fill(150, 150, 150);
    text("SALA DE ESPERA", width/2, 90);

    // Caixa do Status
    rectMode(CENTER);
    if (statusMessage.contains("MATCH_FOUND")) {
        fill(0, 150, 0, 80);
        stroke(0, 255, 0);
    } else {
        fill(50, 55, 65);
        stroke(100, 150, 255);
    }
    strokeWeight(2);
    rect(width/2, 140, 350, 50, 10);
    
    // Texto do Status
    fill(255, 200, 0);
    textSize(18);
    text(statusMessage, width/2, 147);
    
    // Reset do desenho de retangulos para o padrao
    rectMode(CORNER);
    strokeWeight(1);
    noStroke();

    // Top Scores
    fill(40, 45, 55);
    rect(100, 190, 400, 220, 10);

    fill(100, 200, 255);
    textSize(22);
    text("TOP SCORES", width/2, 230);

    // Texto da Lista de Scores
    textSize(18);
    fill(220);
    String listaVertical = topScores.replace(" ", "\n");
    text(listaVertical, width/2, 275);
  }

  void handleNetworkMessage(String msg) {
    if (msg.startsWith("QUEUE_STATUS")) {
        statusMessage = msg;
    }
    else if (msg.equals("MATCH_FOUND")) {
        statusMessage = "Partida encontrada! Entrando na Arena!";
    }
    else if (msg.startsWith("TOP_SCORES")) {
        topScores = msg.replace("TOP_SCORES","");
    }
  }
}
