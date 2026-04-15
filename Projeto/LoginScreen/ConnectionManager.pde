import java.io.*;
import java.net.*;

class ConnectionManager {

  Socket socket;
  BufferedReader input;
  PrintWriter output;

  String lastMessage = null;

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

    } catch (Exception e) {
      e.printStackTrace();
    }
  }

  void send(String msg) {
    output.println(msg);
  }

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
  
}