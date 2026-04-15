class LobbyScreen {

  ConnectionManager connection;

  LobbyScreen(ConnectionManager conn) {
    this.connection = conn;
  }

  void draw() {
    background(230);

    // Título
    fill(0);
    textAlign(CENTER);
    textSize(26);
    text("Lobby - Sala de Espera", width/2, 60);

    // Mensagem de Status (Feedback do servidor)
    textSize(18);
    text(statusMessage, width/2, 120);

  }

  void update() {
    connection.update();
    // =====================
    // RECEBER MENSAGENS
    // =====================
    if (connection.lastMessage != null) {

        if (connection.lastMessage.startsWith("QUEUE_STATUS")) {
            statusMessage = connection.lastMessage;
        }

        if (connection.lastMessage.equals("MATCH_FOUND")) {
            statusMessage = "Partida encontrada, entrando na Arena...! ";
        }

        // refresh
        connection.lastMessage = null;
    }
}
}
