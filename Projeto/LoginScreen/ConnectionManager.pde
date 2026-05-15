class ConnectionManager implements Runnable{

  Socket socket;
  BufferedReader input;
  PrintWriter output;
  
  ArrayList<String> messages = new ArrayList<String>(); // fila para armazenar mensagens recebidas
  Thread listenerThread;  // thread própria

  ConnectionManager() {

    try {

      // Conecta ao servidor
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


  // Envia mensagem ao servidor
  void send(String msg) {
    output.println(msg);
  }


  // Thread que fica continuamente à escuta de mnensagens vindas do servidor
  public void run() {

    try{

      while (socket != null && !socket.isClosed()) {
        String msg = input.readLine();

        if (msg != null){
          synchronized(messages) { // Evitar que a mensagem não seja modificada simultaneamente
            messages.add(msg);
          }
          println("Mensagem recebida: " + msg);
        }

      }
    } catch (Exception e){
      println("Erro na conexão: " + e.getMessage());
    }
  }

  // Recebe a próxima mensagem
  String getNextMessage(){

    synchronized(messages){
      
      if(messages.size() > 0){
        return messages.remove(0);
      }
      
      return null;
    }
  }
}
