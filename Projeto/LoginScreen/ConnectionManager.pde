import java.io.*;
import java.net.*;
import java.util.ArrayList;

class ConnectionManager implements Runnable{

  Socket socket;
  BufferedReader input;
  PrintWriter output;
  
  ArrayList<String> messages = new ArrayList<String>();
  Thread listenerThread;

  ConnectionManager() {

    try {

      socket = new Socket("localhost", 1234);

      input =
        new BufferedReader(
          new InputStreamReader(
            socket.getInputStream()
          )
        );

      output =
        new PrintWriter(
          socket.getOutputStream(),
          true
        );

      println("Ligado ao servidor");

      // Inciar a Thread de escuta
      listenerThread = new Thread(this);
      listenerThread.start();

    } catch (Exception e) {
      e.printStackTrace();
      println("Liga o servidor Erlang faz favor!");
    }
  }

  void send(String msg) {
    output.println(msg);
  }
/*
  String receive() {

    try {
      return input.readLine();
    } catch (Exception e) {
      e.printStackTrace();
    }

    return "";
  }

  void update() {
  try {
    if (input.ready()) {
      lastMessage = input.readLine();
    }
  } catch (Exception e) {
    e.printStackTrace();
  }
  }
*/

  public void run() {
    try{
      while (socket != null && !socket.isClosed()) {
        String msg = input.readLine();
        if (msg != null){
          synchronized(messages) {
            messages.add(msg);
          }
          println("Mensagem recebida: " + msg);
        }
      }
    } catch (Exception e){
      println("Erro na conexão: " + e.getMessage());
    }
  }

  String getNextMessage(){
    synchronized(messages){
      if(messages.size() > 0){
        return messages.remove(0);
      }
      return null;
    }
  }
}