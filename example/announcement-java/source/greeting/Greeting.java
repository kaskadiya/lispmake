package greeting;

/** A greeting for one name, as a class rather than a program. */
public final class Greeting {
    private Greeting() {
    }

    public static String of(String name) {
        return "Hello, " + name + ".";
    }
}
