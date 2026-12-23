// Accessed on the main queue. A ticket belongs to exactly one scan window.
typedef struct {
    unsigned ticket;
    double expires, quietUntil;
} SDTrigger;

static inline void SDDisarm(SDTrigger *trigger) {
    trigger->expires = 0;
    trigger->ticket++;
}
static inline int SDArmed(SDTrigger *trigger, unsigned ticket, double now) {
    return ticket == trigger->ticket && now < trigger->expires;
}
static inline int SDPress(SDTrigger *trigger, double now, int volume) {
    if (volume) {
        int repeated = now < trigger->quietUntil;
        trigger->quietUntil = now + 0.65;
        if (repeated) return 0;
    }
    if (now < trigger->expires) return 0;
    trigger->ticket++;
    trigger->expires = now + 5.0;
    return 1;
}
