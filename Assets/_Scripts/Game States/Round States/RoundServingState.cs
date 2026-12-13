using UnityEngine;

public class RoundServingState : RoundBaseState
{
    public override void EnterState(RoundManager round)
    {
        RatController rat = round.GetCurrentRat();

        if (rat == null)
        {
            round.AdvanceAfterCustomer();
            return;
        }

        rat.PausePatience();

        ServeResult? result = round.cheeseController.ServeCurrentCut(rat);

        if (!result.HasValue)
        {
            // Nothing was cut: go back to cutting.
            round.SwitchState(round.cuttingState);
            return;
        }

        round.CompleteServe(rat, result.Value);
    }

    public override void UpdateState(RoundManager round)
    {

    }
}
