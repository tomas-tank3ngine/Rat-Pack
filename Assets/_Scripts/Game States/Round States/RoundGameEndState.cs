using UnityEngine;

public class RoundGameEndState : RoundBaseState
{
    // Win after the last round, or lose at zero stars.
    public override void EnterState(RoundManager round)
    {
        Debug.Log("Entered end game State");

        round.Hud.ShowGameEnd(round);
    }
    public override void UpdateState(RoundManager round)
    {

    }
}
