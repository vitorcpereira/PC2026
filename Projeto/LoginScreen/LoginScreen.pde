import java.io.*;
import java.net.*;
import java.util.ArrayList;

ConnectionManager connection;

LobbyScreen lobby;

ArenaScreen arena; 


String currentScreen = "LOGIN";   // aonde estamos atualmente (login, lobby, arena)


// Variáveis para os campos de texto
String username = "";
String password = "";

// Variáveis de estado
String statusMessage = "Bem-vindo! Insira os seus dados.";
boolean usernameSelected = false; // selecionou o campo username?
boolean passwordSelected = false; // selecionou o campo password?
boolean inGame = false;  // jogador está na arena?


void setup() {
    size(600, 450); 
    connection = new ConnectionManager();
    lobby = new LobbyScreen(connection);
    arena = new ArenaScreen(connection);
}


void draw() {
    // Processar todas as mensgens do servidor
    String msg = connection.getNextMessage();

    while (msg != null) {

        // Login bem sucedido
        if (msg.equals("LOGIN_OK")) {
            statusMessage = "Login feito!";
        }

        // Entrou na fila de espera, vai para a tela lobby
        else if (msg.equals("JOINED_QUEUE")) {  
            currentScreen = "LOBBY";
            statusMessage = "Estas na sala de espera";
        }

        // Encontrou partida, vai para a tela da arena
        else if (msg.equals("MATCH_FOUND")) {
            arena.setLocalUser(username);
            currentScreen = "ARENA";
            statusMessage = "Partida encontrada!";
        }

        // Acabou a partida, vai para a tela de login
        else if(msg.startsWith("MATCH_END")){
            statusMessage = "GAME OVER!" + msg.replace("MATCH_END ", "");
            currentScreen = "LOGIN";
            inGame = false;
        }

        // Mensgaens genéricas para login
        else if (!currentScreen.equals("LOBBY") && !currentScreen.equals("ARENA")) {
            statusMessage = msg;
        }

        // Processar mensagens do lobby
        if (currentScreen.equals("LOBBY")) {
            lobby.handleNetworkMessage(msg);
        }

        // Processar mensagens da arena
        else if (currentScreen.equals("ARENA")) {
            arena.handleNetworkMessage(msg);
        }

        msg = connection.getNextMessage();
    }


    // Desenhar a tela atual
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


   // Mensagem de Status (Feedback do servidor) -> verde se OK, vermelho se erro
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


    // Caixa Username -> azul se está selecionada, cinzento se não
    if (usernameSelected) stroke(0, 100, 255); else stroke(150);
    fill(255);
    rect(250, 130, 200, 35, 5);


    // Caixa Password  -> azul se está selecionada, cinzento se não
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

    // Botão Lobby (entrar no jogo)
    fill(150, 100, 250);
    rect(200, 380, 220, 40, 8);
    fill(255);
    text("ENTRAR NO JOGO/LOBBY", 310, 405);
}



// Detectar clique do rato
void mousePressed() {

    // Se está no login
    if (currentScreen.equals("LOGIN")) {

        // Selecionar campo Username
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


        // Botão LOGIN
        if (mouseX > 200 && mouseX < 300 && mouseY > 250 && mouseY < 295) {
            connection.send("LOGIN " + username + " " + password);
            
        }

        // Botão REGISTER
        else if (mouseX > 320 && mouseX < 420 && mouseY > 250 && mouseY < 295) {
            connection.send("REGISTER " + username + " " + password);
            
        }

        // Botão DELETE
        else if (mouseX > 200 && mouseX < 420 && mouseY > 315 && mouseY < 360) {
            connection.send("DELETE");
            
            if (statusMessage.equals("DELETE_OK")) {
                username = "";
                password = "";
            }        
        }

        // Botão ENTRAR NO LOBBY/JOGO
        else if (mouseX > 200 && mouseX < 420 && mouseY > 380 && mouseY < 420) {
            connection.send("JOIN_QUEUE");
        }
    }

}


// Capturar teclado
void keyPressed() {

    //  Se está na arena, controla o movimento
    if (inGame) {
        if (keyCode == LEFT) arena.leftPressed = true;
        if (keyCode == RIGHT) arena.rightPressed = true;
        if (keyCode == UP) arena.forwardPressed = true;
        return;
    }

    // Se está no login, digita no campo USERNAME
    if (usernameSelected) {
        if (key == BACKSPACE && username.length() > 0) {
            username = username.substring(0, username.length() - 1);
        } else if (key != ENTER && key != RETURN && key != TAB && key != ESC) {
            username += key;
        }
    } 

    // Se está no login, digita no campo PASSWORD
    else if (passwordSelected) {
        if (key == BACKSPACE && password.length() > 0) {
            password = password.substring(0, password.length() - 1);
        } else if (key != ENTER && key != RETURN && key != TAB && key != ESC) {
            password += key;
        }
    }
}

// Soltar teclas durante o jogo
void keyReleased() {
    if (inGame) {
        if (keyCode == LEFT) arena.leftPressed = false;
        if (keyCode == RIGHT) arena.rightPressed = false;
        if (keyCode == UP) arena.forwardPressed = false;
    }
}
