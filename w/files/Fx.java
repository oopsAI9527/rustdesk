import javafx.application.*; import javafx.scene.*; import javafx.scene.layout.*; import javafx.scene.control.*; import javafx.stage.*;
public class Fx extends Application {
  static void log(String s) { System.out.println(s); System.out.flush(); }
  public void start(Stage st) {
    boolean full = getParameters().getRaw().contains("full");
    Scene sc = new Scene(new StackPane(new Label("JavaFX test")), 900, 600);
    sc.setOnMousePressed(e -> log("BTN " + (int) e.getScreenX() + " " + (int) e.getScreenY()));
    sc.setOnKeyPressed(e -> log("KEY " + e.getCode()));
    st.setTitle("Fx"); st.setScene(sc); st.setFullScreenExitHint(""); st.setFullScreenExitKeyCombination(javafx.scene.input.KeyCombination.NO_MATCH); st.setFullScreen(full); st.show(); st.toFront(); log("SHOWN full=" + st.isFullScreen());
  }
  public static void main(String[] a) { launch(a); }
}
