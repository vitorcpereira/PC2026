import processing.core.PApplet;
import java.io.*;
import java.net.*;

public class ClientGame extends PApplet {

    // Instância da ligação
    ConnectionManager connection;

    // Variáveis de interface

    // Variáveis para os campos de texto
    String username = "";
    String password = "";

    // Variáveis de estado
    String statusMessage = "Bem-vindo! Insira os seus dados.";
    boolean usernameSelected = false;
    boolean passwordSelected = false;


    @Override
    public void settings() {
        size(600, 450);
    }

    @Override
    public void setup() {
        // Tenta ligar ao servidor Erlang
        connection = new ConnectionManager();
    }

    @Override
    public void draw() {
        background(240);

        // Título
        fill(0);
        textSize(26);
        textAlign(CENTER);
        text("Arena Survival - Login", width/2, 60);

        // Mensagem de Status (Feedback do servidor)
        textSize(14);
        if (statusMessage.contains("OK")) fill(0, 150, 0); // Verde se for OK
        else fill(200, 0, 0);  // Vermelho se for erro
        text(statusMessage, width/2, 100);

        // Desenho dos Campos de Texto
        textAlign(LEFT);
        textSize(18);
        fill(0);
        text("Username:", 150, 155);
        text("Password:", 150, 205);

        // Caixa Username
        if (usernameSelected) stroke(0, 100, 255); else stroke(150); // Borda azul se selecionado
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

        // --- BOTÕES ---
        noStroke();

        // Botão Login (Verde)
        fill(100, 200, 100); 
        rect(200, 250, 100, 45, 8); 


        // Botão Register (Azul)
        fill(100, 150, 250);
        rect(320, 250, 100, 45, 8);


        // Botão Delete (Vermelho)
        fill(250, 100, 100);
        rect(200, 315, 220, 45, 8);

        // Texto dos Botões
        fill(255);
        textAlign(CENTER);
        textSize(16);
        text("LOGIN", 250, 278);
        text("REGISTER", 370, 278);
        text("APAGAR CONTA", 310, 343);
    }


    // =========================
    // Detetar clique do rato
    // =========================

    @Override
    public void mousePressed() {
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

        // Ações dos Botões

        // LOGIN
        if (mouseX > 200 && mouseX < 300 && mouseY > 250 && mouseY < 295) {
            connection.send("LOGIN " + username + " " + password);
            statusMessage = connection.receive();
        }

        // REGISTER
        else if (mouseX > 320 && mouseX < 420 && mouseY > 250 && mouseY < 295) {
            connection.send("REGISTER " + username + " " + password);
            statusMessage = connection.receive();
        }

        // DELETE (Só funciona se estiver logado)
        else if (mouseX > 200 && mouseX < 420 && mouseY > 315 && mouseY < 360) {
            connection.send("DELETE");
            statusMessage = connection.receive();
            if (statusMessage.equals("DELETE_OK")) { 
                username = ""; 
                password = ""; 
            }
        }
    }


    // =========================
    // Capturar teclado
    // =========================

    @Override
    public void keyPressed() {
        if (usernameSelected) {

            if (key == BACKSPACE && username.length() > 0) {
                username = username.substring(0, username.length() - 1);
            } else if (key != ENTER && key != RETURN && key != TAB && key != ESC) {
                username += key;
            }

        } 
        else if (passwordSelected) {

            if (key == BACKSPACE && password.length() > 0){
                password = password.substring(0, password.length() - 1);
            } else if (key != ENTER && key != RETURN && key != TAB && key != ESC) {
                password += key;
            }
        }
    }

    public static void main(String[] args) {
        PApplet.main("ClientGame");
    }
}

// Classe de Conexão 
class ConnectionManager {
    
    Socket socket;
    BufferedReader input;
    PrintWriter output;

    ConnectionManager() {
        try {
            socket = new Socket("localhost", 1234);
            input = new BufferedReader(new InputStreamReader(socket.getInputStream()));
            output = new PrintWriter(socket.getOutputStream(), true);
            System.out.println("Ligado ao servidor com sucesso!");
        } catch (Exception e) {
            System.out.println("Erro ao ligar ao servidor: " + e.getMessage());
        }
    }

    void send(String msg) {
        output.println(msg);
    }

    String receive() {
        try {
            return input.readLine();
        } catch (Exception e) {
            return "ERRO_CONEXAO";
        }
    }
}