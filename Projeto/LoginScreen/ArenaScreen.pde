class ArenaScreen {
    ConnectionManager connection;
    ArenaScreen(ConnectionManager conn) { this.connection = conn; }
    void draw() {
        background(0);
        text("Arena (falta implementar)", width/2, height/2);
    }
}