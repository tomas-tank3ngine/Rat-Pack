using UnityEngine;
using UnityEngine.UI;


public class StarManager : MonoBehaviour
{
    [SerializeField] private GameObject StarUi;

    public const float MaxStars = 5f;

    [Range(0f, 5f)]
    public float stars = 3f;

    private Slider slider;

    public bool IsEmpty => stars <= 0f;

    private void Awake()
    {
        if (StarUi != null)
            slider = StarUi.GetComponent<Slider>();
    }

    private void Start()
    {
        RefreshUi();
    }

    public void AddStars(float amount)
    {
        stars = Mathf.Clamp(stars + amount, 0f, MaxStars);
        Debug.Log("Stars now: " + stars);
        RefreshUi();
    }

    public void RemoveStars(float amount)
    {
        AddStars(-amount);
    }

    private void RefreshUi()
    {
        // The bar shows the rating itself, not a running total.
        if (slider != null)
            slider.value = stars;
    }
}
