import java.io.*;
import java.net.*;
import java.util.ArrayList;

ConnectionManager connection;

LobbyScreen lobby;

ArenaScreen arena; 


String currentScreen = "LOGIN";


// Variáveis para os campos de texto
String username = "";
String password = "";

// Variáveis de estado
String statusMessage = "Bem-vindo! Insira os seus dados.";
boolean usernameSelected = false;
boolean passwordSelected = false;
boolean inGame = false;

void setup() {
    size(600, 450); 
    connection = new ConnectionManager();
    lobby = new LobbyScreen(connection);
    arena = new ArenaScreen(connection);
}

void draw() {

    String msg = connection.getNextMessage();

    while (msg != null) {

        if (msg.equals("LOGIN_OK")) {
            statusMessage = "Login feito!";
        }
        else if (msg.equals("JOINED_QUEUE")) {
            currentScreen = "LOBBY";
            statusMessage = "Estas na sala de espera";
        }
        else if (msg.equals("MATCH_FOUND")) {
            arena.setLocalUser(username);
            currentScreen = "ARENA";
            statusMessage = "Partida encontrada!";
        }
        else if(msg.startsWith("MATCH_END")){
            statusMessage = "GAME OVER!" + msg.replace("MATCH_END ", "");
            currentScreen = "LOBBY";
            inGame = false;
            connection.send("JOIN_QUEUE"); // !!!!! Junta de novo à fila. Alterar depois?????
        }
        else if (!currentScreen.equals("LOBBY") && !currentScreen.equals("ARENA")) {
            statusMessage = msg;
        }

        if (currentScreen.equals("LOBBY")) {
            lobby.handleNetworkMessage(msg);
        }
        else if (currentScreen.equals("ARENA")) {
            arena.handleNetworkMessage(msg);
        }

        msg = connection.getNextMessage();
    }

    if (currentScreen.equals("LOGIN")) {
        drawLogin();
    } else if (currentScreen.equals("LOBBY")) {
        lobby.draw();
    } else if (currentScreen.equals("ARENA")) {
        arena.draw();
        inGame = true;
    }
}

void drawLogin() {

    background(240);

    // Título
    fill(0);
    textSize(26);
    textAlign(CENTER);
    text("Arena Survival - Login", width/2, 60);

   // Mensagem de Status (Feedback do servidor)
    textSize(14);
    if (statusMessage.contains("OK")) fill(0, 150, 0);
    else fill(200, 0, 0);
    text(statusMessage, width/2, 100);

    // Desenho dos Campos de Texto
    textAlign(LEFT);
    textSize(18);
    fill(0);
    text("Username:", 150, 155);
    text("Password:", 150, 205);

    // Caixa Username
    if (usernameSelected) stroke(0, 100, 255); else stroke(150);
    fill(255);
    rect(250, 130, 200, 35, 5);

    // Caixa Password
    if (passwordSelected) stroke(0, 100, 255); else stroke(150);
    fill(255);
    rect(250, 180, 200, 35, 5);

    // Escrever o texto dentro das caixas
    fill(50);
    text(username, 260, 155);

    // Mostra asteriscos em vez da password real
    String maskedPass = password.replaceAll(".", "*");
    text(maskedPass, 260, 205);
    
    // Botões
    noStroke();

    // Botão Login (Verde)
    fill(100, 200, 100);
    rect(200, 250, 100, 45, 8);

    // Botão Register (Azul)
    fill(100, 150, 250);
    rect(320, 250, 100, 45, 8);

    // Botão Apagar Conta (Vermelho)
    fill(250, 100, 100);
    rect(200, 315, 220, 45, 8);

    // Texto dos Botões
    fill(255);
    textAlign(CENTER);
    textSize(16);
    text("LOGIN", 250, 278);
    text("REGISTER", 370, 278);
    text("APAGAR CONTA", 310, 343);

    // NOVO BOTÃO (Lobby)
    fill(150, 100, 250);
    rect(200, 380, 220, 40, 8);
    fill(255);
    text("ENTRAR NO JOGO/LOBBY", 310, 405);
}

// =========================
// Detectar clique do rato
// =========================
void mousePressed() {

    // =====================
    // LOGIN SCREEN
    // =====================

    // Selecionar campo Username
    if (currentScreen.equals("LOGIN")) {

        if (mouseX > 250 && mouseX < 450 && mouseY > 130 && mouseY < 165) {
            usernameSelected = true;
            passwordSelected = false;
            statusMessage = "A digitar username...";
        }

        // Selecionar campo Password
        else if (mouseX > 250 && mouseX < 450 && mouseY > 180 && mouseY < 215) {
            usernameSelected = false;
            passwordSelected = true;
             statusMessage = "A digitar password...";
        }

            // Clicar fora (desselecionar)
        else {
            usernameSelected = false;
            passwordSelected = false;
        }

        // Ação: LOGIN
        if (mouseX > 200 && mouseX < 300 && mouseY > 250 && mouseY < 295) {
            connection.send("LOGIN " + username + " " + password);
            
        }

        // Ação: REGISTER
        else if (mouseX > 320 && mouseX < 420 && mouseY > 250 && mouseY < 295) {
            connection.send("REGISTER " + username + " " + password);
            
        }

        // Ação: DELETE
        else if (mouseX > 200 && mouseX < 420 && mouseY > 315 && mouseY < 360) {
            connection.send("DELETE");
            
            if (statusMessage.equals("DELETE_OK")) {
                username = "";
                password = "";
            }        
        }

        // ENTRAR NO LOBBY/JOGO
        else if (mouseX > 200 && mouseX < 420 && mouseY > 380 && mouseY < 420) {
            connection.send("JOIN_QUEUE");
        }
    }

}

// =========================
// Capturar teclado
// =========================
void keyPressed() {

    //  SE ESTÁ NA ARENA (JOGO)
    if (inGame) {
        if (keyCode == LEFT) arena.leftPressed = true;
        if (keyCode == RIGHT) arena.rightPressed = true;
        if (keyCode == UP) arena.forwardPressed = true;
        return; // MUITO IMPORTANTE (não entra no resto)
    }

    // LOGIN (o que já tens)
    if (usernameSelected) {
        if (key == BACKSPACE && username.length() > 0) {
            username = username.substring(0, username.length() - 1);
        } else if (key != ENTER && key != RETURN && key != TAB && key != ESC) {
            username += key;
        }
    } 
    else if (passwordSelected) {
        if (key == BACKSPACE && password.length() > 0) {
            password = password.substring(0, password.length() - 1);
        } else if (key != ENTER && key != RETURN && key != TAB && key != ESC) {
            password += key;
        }
    }
}

void keyReleased() {
    if (inGame) {
        if (keyCode == LEFT) arena.leftPressed = false;
        if (keyCode == RIGHT) arena.rightPressed = false;
        if (keyCode == UP) arena.forwardPressed = false;
    }
}
