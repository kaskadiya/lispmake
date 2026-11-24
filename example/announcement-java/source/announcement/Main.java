package announcement;

import greeting.Greeting;

/** The program the packaged jar starts at. */
public final class Main {
    private Main() {
    }

    public static void main(String[] arguments) {
        String subject = arguments.length > 0 ? arguments[0] : "the build is complete";
        System.out.println(new Announcement(subject).render());
        System.out.println(Greeting.of(subject));
        System.out.println("Built by lispmake.");
    }
}
