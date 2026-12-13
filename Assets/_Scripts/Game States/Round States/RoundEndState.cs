using UnityEngine;

public class RoundEndState : RoundBaseState
{
    // Between rounds: show the summary and wait for Continue.
    public override void EnterState(RoundManager round)
    {
        Debug.Log("Entered End Round State");

        round.GameplayTimersActive = false;
        round.Hud.ShowRoundSummary(round, round.StartNextRound);
    }
    public override void UpdateState(RoundManager round)
    {

    }
}
