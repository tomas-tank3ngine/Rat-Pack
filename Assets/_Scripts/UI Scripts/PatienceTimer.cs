using UnityEngine;
using UnityEngine.UI;

public class PatienceTimer : MonoBehaviour
{

    public Image patienceWheel;

    public RatController Rat;


    private void Start()
    {
        Rat = GetComponentInParent<RatController>();
    }


    void Update()
    {
        if (Rat == null || patienceWheel == null)
            return;

        // Fill by the share of patience left, not the raw seconds.
        patienceWheel.fillAmount = Rat.maxPatience > 0f ? Rat.patience / Rat.maxPatience : 0f;

        if (Rat.patience <= 0f)
        {
            patienceWheel.enabled = false;
        }
    }
}
