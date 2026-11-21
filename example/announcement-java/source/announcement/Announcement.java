package announcement;

/** One announcement, which a program renders to standard output. */
public final class Announcement {
    private final String subject;

    public Announcement(String subject) {
        this.subject = subject;
    }

    public String render() {
        return "Announcement: " + subject;
    }
}
