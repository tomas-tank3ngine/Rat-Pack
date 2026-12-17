using UnityEngine;
using UnityEngine.UI;

public class RatController : MonoBehaviour
{
    public CustomerOrder order;
    [SerializeField] private Slider patienceSlider;
    [SerializeField] private Image fillColor;
    [SerializeField] private Color highPatience;
    [SerializeField] private Color mediumPatience;
    [SerializeField] private Color lowPatience;

    [SerializeField] public StarManager starManager;

    private Vector3 targetPosition;
    public bool isMoving;
    public float patience;
    public float maxPatience;
    private bool patienceActive;
    private bool despawnOnArrival;

    public float moveSpeed = 5f;
    public int initialSpend;
    public int tipMin;
    public int tipMax;
    public string preferredFlavour;

    public string displayName;
    public string greeting;

    public string DisplayName => string.IsNullOrEmpty(displayName) ? name : displayName;

    private void Awake()
    {
        targetPosition = transform.position;
    }

    private void Update()
    {
        transform.position = Vector3.MoveTowards(
            transform.position,
            targetPosition,
            moveSpeed * Time.deltaTime
        );

        if (Vector3.Distance(transform.position, targetPosition) < 0.05f)
        {
            isMoving = false;

            if (despawnOnArrival)
            {
                Destroy(gameObject);
                return;
            }
        }

        if (!patienceActive)
            return;

        patience -= Time.deltaTime;

        if (patience <= 0)
        {
            patience = 0;
        }

        UpdatePatienceUI();
    }

    public void MoveTo(Vector3 position)
    {
        targetPosition = position;
        isMoving = true;
    }

    // Walk to the exit and remove the rat once it gets there.
    public void LeaveAndDespawn(Vector3 exitPosition)
    {
        PausePatience();

        if (patienceSlider != null)
            patienceSlider.gameObject.SetActive(false);

        despawnOnArrival = true;
        MoveTo(exitPosition);
    }

    // World-space corners of the patience circle above the rat's head, for HUD layout.
    // False when the rat has no circle or it is hidden.
    public bool TryGetPatienceCorners(Vector3[] corners)
    {
        if (patienceSlider == null || !patienceSlider.gameObject.activeInHierarchy)
            return false;

        ((RectTransform)patienceSlider.transform).GetWorldCorners(corners);
        return true;
    }

    public void PausePatience()
    {
        patienceActive = false;
    }

    public void ResumePatience()
    {
        patienceActive = true;
    }

    public void GenerateOrder(string flavour, float weight)
    {
        order = new CustomerOrder
        {
            flavour = flavour,
            requestedWeight = weight
        };
    }

    private void UpdatePatienceUI()
    {
        if (patienceSlider == null || maxPatience <= 0f)
            return;

        float patiencePercent = patience / maxPatience;

        patienceSlider.value = patiencePercent;

        if (fillColor == null)
            return;

        if (patienceSlider.value > 0.6f)
        {
            fillColor.color = highPatience;
        }
        else if (patienceSlider.value > 0.3f)
        {
            fillColor.color = mediumPatience;
        }
        else
        {
            fillColor.color = lowPatience;
        }
    }
}
