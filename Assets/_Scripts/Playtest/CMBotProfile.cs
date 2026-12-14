// How well an autoplay bot plays. Starting guesses from the playtest-bots design, to be tuned against real
// tester logs. Times are game seconds, so they eat patience exactly as a human's would.
public struct CMBotProfile
{
    public string name;
    public float reactionMin, reactionMax;   // "thinking" before cutting
    public float wrongFlavour;               // chance of picking another cheese
    public float sliceErrorSd;               // normal error added to the requested slices
    public int binWhenOffBy;                 // bins a cut this many slices off or more (0 = never bins)
    public float binIfPatienceAbove;         // ... but only while the rat's patience is above this fraction

    public static readonly string[] Names = { "perfect", "good", "average", "sloppy" };

    public static CMBotProfile Get(string name)
    {
        switch (name)
        {
            case "perfect": return Make("perfect", 1f, 1f, 0f, 0f, 0, 0f);
            case "good": return Make("good", 2f, 4f, 0.05f, 1f, 3, 0.4f);
            case "sloppy": return Make("sloppy", 5f, 10f, 0.3f, 4f, 0, 0f);
            default: return Make("average", 3f, 6f, 0.15f, 2f, 4, 0.5f);
        }
    }

    static CMBotProfile Make(string name, float rMin, float rMax, float wrong, float sd, int binOff, float binAbove)
    {
        return new CMBotProfile
        {
            name = name, reactionMin = rMin, reactionMax = rMax, wrongFlavour = wrong,
            sliceErrorSd = sd, binWhenOffBy = binOff, binIfPatienceAbove = binAbove
        };
    }
}
