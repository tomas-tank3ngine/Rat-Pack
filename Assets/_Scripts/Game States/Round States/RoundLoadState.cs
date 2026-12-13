using UnityEngine;

public class RoundLoadState : RoundBaseState
{
    public override void EnterState(RoundManager round)
    {
        round.roundEnded = false;
        round.LoadRoundSettings();
        round.ResetRoundStats();

        if (round.cheeseController != null)
            round.cheeseController.RestockAll();

        round.GenerateRatQueue();
        round.Hud.ShowRoundBanner(round.CurrentRound, round.LastRoundNumber);

        round.SwitchState(round.startState);
    }
    public override void UpdateState(RoundManager round)
    {

    }
}
