using UnityEngine;
using System.Collections.Generic;
using System.Collections;

public class RoundManager : MonoBehaviour
{
    [SerializeField] public bool GameplayTimersActive = false;


    public float currentTimer;
    public bool timerRunning;
    public List<RoundConfigSO> roundProfiles;

    [Header("Camera View Settings")]
    public CameraView currentView;
    public CameraManager cameraManagerScript;
    public List<Transform> cameraTargets = new List<Transform>();
    public enum CameraView
    {
        Counter,
        Cheese1,
        Cheese2,
        Cheese3
    }

    [Header("Round Profile Settings")]
    [SerializeField] public int CurrentRound = 1;
    [Tooltip("Patience for the current round's rats. Set from the round profile, or defaultPatience when the profile has none.")]
    [SerializeField] public float basePatience = 30f;
    [SerializeField] public float defaultPatience = 30f;
    [SerializeField] public int RatsToSpawn;
    [SerializeField] public float SpawnRate;
    [SerializeField] public float DifficultyModifier;
    public bool roundEnded = false;

    [Header("Orders")]
    [Tooltip("Requested weights are rounded to this step, which should match the cheeses' weight per slice.")]
    [SerializeField] public float orderWeightStep = 10f;

    [Header("Penalties")]
    [SerializeField] public float timeoutStarPenalty = 1f;

    [Header("Rat Profile Holder")]
    [SerializeField] public List<RatProfileSO> ratProfiles;

    [Header("Spawned Rats")]
    [SerializeField] public GameObject currentRat;
    [SerializeField] public List<GameObject> queuedRats = new List<GameObject>();

    [Header("Rat Checkpoint Locations")]
    [SerializeField] public List<GameObject> locations = new List<GameObject>();


    [Header("Round States")]
    RoundBaseState currentState;
    public RoundLoadState loadState = new RoundLoadState();
    public RoundStartState startState = new RoundStartState();
    public RoundRatIntroState ratIntroState = new RoundRatIntroState();
    public RoundCuttingState cuttingState = new RoundCuttingState();
    public RoundServingState servingState = new RoundServingState();
    public RoundEndState endState = new RoundEndState();
    public RoundGameEndState gameEndState = new RoundGameEndState();

    [Header("CoRoutine setup")]
    public float introDelay = 1f;
    private Coroutine activeRoutine;

    [Header("Cheese Controller Setup")]
    [SerializeField] public CheeseController cheeseController;

    [Header("Star Manager")]
    [SerializeField] public StarManager StarManager;

    // Per-round tallies for the round summary.
    public class RoundStats
    {
        public int served;
        public int perfect;
        public int timedOut;
        public int wasted;
        public float starsAtStart;
    }

    public RoundStats Stats { get; private set; } = new RoundStats();
    public RoundStats TotalStats { get; private set; } = new RoundStats();
    public bool GameWon { get; private set; }
    public bool GameOver { get; private set; }

    private GameHud hud;
    public GameHud Hud => hud != null ? hud : (hud = GameHud.FindOrCreate());

    public bool IsCheeseView => currentView != CameraView.Counter;

    // Slices thrown away (binned) this round.
    public void RecordWaste(int slices)
    {
        Stats.wasted += slices;
        TotalStats.wasted += slices;
    }

    public bool CanServe =>
        currentState == cuttingState &&
        currentRat != null &&
        !GameOver;

    public int LastRoundNumber
    {
        get
        {
            int last = 0;
            foreach (var profile in roundProfiles)
            {
                if (profile != null && profile.roundNumber > last)
                    last = profile.roundNumber;
            }
            return last;
        }
    }

    public bool IsLastRound => CurrentRound >= LastRoundNumber;


    void Start()
    {
        cameraManagerScript = GetComponent<CameraManager>();
        hud = GameHud.FindOrCreate();

        TotalStats.starsAtStart = StarManager != null ? StarManager.stars : 0f;

        CMLog.Init();

        currentState = loadState;
        currentState.EnterState(this);
    }

    void Update()
    {
        if (GameOver)
            return;

        CheckCurrentRatPatience();

        currentState.UpdateState(this);

        if (CMLog.SnapshotDue())
        {
            RatController current = GetCurrentRat();
            CMLog.Event("snapshot", "round", CurrentRound, "stars", Stars, "queue", queuedRats.Count,
                "patience", current != null ? current.patience : -1f, "view", ViewName(currentView));
        }

        if (!GameplayTimersActive)
            return;

        if (!timerRunning)
            return;

        currentTimer -= Time.deltaTime;

        if (currentTimer <= 0f)
        {
            currentTimer = 0f;
            timerRunning = false;

            OnSpawnTimerFinished();
        }
    }

    private void CheckCurrentRatPatience()
    {
        if (currentRat == null || currentState != cuttingState)
            return;

        RatController rat = currentRat.GetComponent<RatController>();

        if (rat.patience > 0f)
            return;

        Debug.Log("Current rat ran out of patience");

        StarManager.RemoveStars(timeoutStarPenalty);
        Stats.timedOut++;
        TotalStats.timedOut++;

        CMLog.Event("timeout", "rat", rat.DisplayName, "want_grams", rat.order.requestedWeight, "stars", Stars);

        Hud.HideOrder();
        Hud.ShowFeedback(rat.DisplayName + " gave up!  " + GameHud.FormatStarChange(-timeoutStarPenalty), GameHud.BadColor);

        rat.LeaveAndDespawn(locations[2].transform.position);
        currentRat = null;

        ChangeCameraView(CameraView.Counter);
        AdvanceAfterCustomer();
    }

    public void SwitchState(RoundBaseState newState)
    {
        Debug.Log("State switch from: " + currentState + " > " + newState);
        currentState = newState;
        currentState.EnterState(this);
    }

    public void StartSpawnTimer()
    {
        currentTimer = SpawnRate;
        timerRunning = true;
    }

    public void OnSpawnTimerFinished()
    {
        // One rat at the counter at a time: the next rat comes up when the current one leaves.
    }

    //Detect which round we are in and set the appropriate settings
    public void LoadRoundSettings()
    {
        foreach (var roundProfile in roundProfiles)
        {
            if (roundProfile != null && CurrentRound == roundProfile.roundNumber)
            {
                RatsToSpawn = roundProfile.ratCount;
                SpawnRate = roundProfile.spawnRate;
                DifficultyModifier = roundProfile.DifficultyModifier;
                basePatience = roundProfile.basePatience > 0f ? roundProfile.basePatience : defaultPatience;

                Debug.Log("Loaded Round " + roundProfile.roundNumber);
                return;
            }
        }

        Debug.LogWarning("No round profile for round " + CurrentRound);
    }

    public void ResetRoundStats()
    {
        Stats = new RoundStats
        {
            starsAtStart = StarManager != null ? StarManager.stars : 0f
        };
    }

    //Using settings from the current round, spawn that many rats (choosing randomly from the selection of rat profiles),
    //and set inactive until they come up to the counter
    public void GenerateRatQueue()
    {
        int step = Mathf.Max(1, Mathf.RoundToInt(orderWeightStep));

        for (int i = 0; i < RatsToSpawn; i++)
        {
            // Pick random rat profile
            RatProfileSO selectedProfile = ratProfiles[Random.Range(0, ratProfiles.Count)];

            // Create rat
            GameObject rat = Instantiate(selectedProfile.ratPrefab);

            // Rename for organization
            rat.name = selectedProfile.ratName;
            var ratController = rat.GetComponent<RatController>();
            ratController.moveSpeed = 5;
            ratController.displayName = selectedProfile.ratName;
            ratController.preferredFlavour = selectedProfile.preferredFlavour.ToString();
            ratController.initialSpend = selectedProfile.initialSpend;
            ratController.tipMin = selectedProfile.tipMin;
            ratController.tipMax = selectedProfile.tipMax;
            ratController.patience = basePatience;
            ratController.maxPatience = basePatience;
            ratController.starManager = StarManager;

            if (selectedProfile.dialogueLines != null && selectedProfile.dialogueLines.Count > 0)
            {
                ratController.greeting =
                    selectedProfile.dialogueLines[Random.Range(0, selectedProfile.dialogueLines.Count)];
            }

            CustomerOrder newOrder = new CustomerOrder();

            newOrder.flavour =
                selectedProfile.preferredFlavour.ToString();

            // Ask for a whole number of slices, so a perfect cut is always possible.
            int minSlices = Mathf.Max(1, Mathf.CeilToInt(selectedProfile.minRequestedWeight / (float)step));
            int maxSlices = Mathf.Max(minSlices, Mathf.FloorToInt(selectedProfile.maxRequestedWeight / (float)step));
            newOrder.requestedWeight = Random.Range(minSlices, maxSlices + 1) * step;

            ratController.order = newOrder;

            // Disable until spawned later
            rat.SetActive(false);

            // Store in queue/list
            queuedRats.Add(rat);

            // Set initial position to first location (waitlist spawn point)
            rat.transform.position = locations[0].transform.position;
        }
    }

    public void MoveRatToCounter(GameObject rat)
    {
        rat.GetComponent<RatController>().MoveTo(locations[1].transform.position);
    }
    public void MoveRatToExit(GameObject rat)
    {
        rat.GetComponent<RatController>().MoveTo(locations[2].transform.position);
    }

    public void ShowUiMessage()
    {
        RatController rat = GetCurrentRat();

        if (rat != null)
            Hud.ShowOrder(rat, orderWeightStep);
    }

    public void RunRatIntroSequence()
    {
        if (activeRoutine != null)
            StopCoroutine(activeRoutine);

        activeRoutine = StartCoroutine(RatIntroRoutine());
    }

    private IEnumerator RatIntroRoutine()
    {
        // Wait for movement to finish
        while (currentRat != null && currentRat.GetComponent<RatController>().isMoving)
        {
            yield return null;
        }

        ShowUiMessage();

        RatController arrived = GetCurrentRat();
        if (arrived != null)
        {
            CMLog.Event("rat_arrive", "rat", arrived.DisplayName, "flavour", arrived.order.flavour,
                "want_grams", arrived.order.requestedWeight,
                "want_slices", Mathf.RoundToInt(arrived.order.requestedWeight / Mathf.Max(0.0001f, orderWeightStep)),
                "patience", arrived.patience);
        }

        yield return new WaitForSeconds(introDelay);

        if (!GameOver && currentRat != null)
            SwitchState(cuttingState);
    }

    // Called by the CheeseController when the player confirms a cut.
    public void ServeCurrentRat()
    {
        if (!CanServe)
            return;

        SwitchState(servingState);
    }

    // Scores a serve, sends the rat away and brings up the next one.
    public void CompleteServe(RatController rat, ServeResult result)
    {
        StarManager.AddStars(result.starDelta);

        Stats.served++;
        TotalStats.served++;

        if (result.combinedPoints == 0)
        {
            Stats.perfect++;
            TotalStats.perfect++;
        }

        float want = rat.order.requestedWeight;
        CMLog.Event("serve", "rat", rat.DisplayName, "cheese", result.cheeseName, "flavour_match", result.flavourMatch,
            "grams", result.deliveredWeight, "want_grams", want,
            "error_pct", want > 0f ? System.Math.Round((result.deliveredWeight - want) / want * 100.0, 1) : 0.0,
            "rating", result.rating, "star_delta", result.starDelta, "stars", Stars, "patience_left", rat.patience);

        string stars = GameHud.FormatStarChange(result.starDelta);

        Color color = result.starDelta > 0f ? GameHud.GoodColor
            : result.starDelta < 0f ? GameHud.BadColor
            : GameHud.NeutralColor;

        string detail = result.flavourMatch ? "" : "  (wrong flavour)";
        Hud.ShowFeedback(result.rating + "!  " + stars + detail, color);
        Hud.HideOrder();

        rat.LeaveAndDespawn(locations[2].transform.position);
        currentRat = null;

        ChangeCameraView(CameraView.Counter);
        AdvanceAfterCustomer();
    }

    // After a rat leaves: lose at zero stars, else next rat, else end the round.
    public void AdvanceAfterCustomer()
    {
        if (StarManager != null && StarManager.IsEmpty)
        {
            EndGame(false);
            return;
        }

        if (queuedRats.Count > 0)
            SwitchState(startState);
        else
            EndRound();
    }

    public void ViewCounter()
    {
        ChangeCameraView(CameraView.Counter);
    }

    public void ViewCheese1()
    {
        ChangeCameraView(CameraView.Cheese1);
    }

    public void ViewCheese2()
    {
        ChangeCameraView(CameraView.Cheese2);
    }

    public void ViewCheese3()
    {
        ChangeCameraView(CameraView.Cheese3);
    }

    public void ChangeCameraView(CameraView cameraView)
    {
        if (cameraView == currentView)
            return;

        int index = (int)cameraView;

        if (index >= cameraTargets.Count)
        {
            Debug.LogError(
                "Camera target index out of range!"
            );

            return;
        }

        if (cameraTargets[index] == null)
        {
            Debug.LogError(
                "Camera target is missing for: " +
                cameraView
            );

            return;
        }

        Transform target = cameraTargets[index];

        bool isCounterView =
            cameraView == CameraView.Counter;

        if (cameraManagerScript != null)
        {
            cameraManagerScript.SetView(
                target,
                isCounterView
            );
        }

        switch (cameraView)
        {
            case CameraView.Cheese1:
                cheeseController.SetActiveCheese(0);
                break;

            case CameraView.Cheese2:
                cheeseController.SetActiveCheese(1);
                break;

            case CameraView.Cheese3:
                cheeseController.SetActiveCheese(2);
                break;
        }

        currentView = cameraView;

        CMLog.Event("view", "to", ViewName(cameraView));

        Debug.Log("Changed to: " + cameraView);
    }

    public RatController GetCurrentRat()
    {
        if (currentRat == null) return null;
        return currentRat.GetComponent<RatController>();
    }

    public void EndRound()
    {
        if (roundEnded)
            return;

        roundEnded = true;
        GameplayTimersActive = false;
        timerRunning = false;

        // A piece still on the scale is thrown out: wheels restock next round.
        cheeseController.DiscardPiece();

        CMLog.Event("round_end", "round", CurrentRound, "served", Stats.served, "perfect", Stats.perfect,
            "timed_out", Stats.timedOut, "wasted", Stats.wasted, "stars", Stars);

        Debug.Log("ROUND ENDED");

        if (IsLastRound)
        {
            EndGame(true);
            return;
        }

        SwitchState(endState);
    }

    public void EndGame(bool won)
    {
        if (GameOver)
            return;

        // A piece still on the scale is thrown out (and counted) when the game ends.
        cheeseController.DiscardPiece();

        roundEnded = true;
        GameWon = won;

        CMLog.Event("game_end", "won", won, "rounds_played", CurrentRound, "served", TotalStats.served,
            "perfect", TotalStats.perfect, "timed_out", TotalStats.timedOut, "wasted", TotalStats.wasted,
            "stars", Stars, "play_time", System.Math.Round(CMLog.Elapsed, 1));
        // The file stays open for the bot's result line; OnDestroy (Play again, Main menu, quit) closes it.

        GameplayTimersActive = false;
        timerRunning = false;

        if (activeRoutine != null)
            StopCoroutine(activeRoutine);

        ClearRats();

        Debug.Log(won ? "GAME WON" : "GAME OVER");

        SwitchState(gameEndState);
        GameOver = true;
    }

    public void StartNextRound()
    {
        CurrentRound++;

        Debug.Log("STARTING ROUND: " + CurrentRound);

        roundEnded = false;

        ClearRats();

        SwitchState(loadState);
    }

    private void ClearRats()
    {
        foreach (GameObject rat in queuedRats)
        {
            if (rat != null)
                Destroy(rat);
        }

        queuedRats.Clear();

        if (currentRat != null)
        {
            currentRat.GetComponent<RatController>().LeaveAndDespawn(locations[2].transform.position);
            currentRat = null;
        }

        Hud.HideOrder();
    }

    private float Stars => StarManager != null ? StarManager.stars : 0f;

    private static string ViewName(CameraView view)
    {
        return view.ToString().ToLowerInvariant();   // counter, cheese1, cheese2, cheese3
    }

    // Leaving the scene: Play again, Main menu or quit. Mid-game, that is a quit.
    private void OnDestroy()
    {
        if (!GameOver)
            CMLog.Event("quit", "round", CurrentRound, "stars", Stars, "play_time", System.Math.Round(CMLog.Elapsed, 1));

        CMLog.Close();
    }

    public bool IsRoundComplete()
    {
        return queuedRats.Count <= 0 && currentRat == null;
    }
}
