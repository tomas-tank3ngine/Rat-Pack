using UnityEngine;

public class RoundStartState : RoundBaseState
{
    // Bring the next rat in the queue up to the counter.
    public override void EnterState(RoundManager round)
    {
        if (round.queuedRats.Count == 0)
        {
            round.EndRound();
            return;
        }

        round.queuedRats[0].SetActive(true);
        round.currentRat = round.queuedRats[0];
        round.queuedRats.RemoveAt(0);
        round.StartSpawnTimer();
        round.SwitchState(round.ratIntroState);
    }
    public override void UpdateState(RoundManager round)
    {

    }
}
