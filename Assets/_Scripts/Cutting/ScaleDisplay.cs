using UnityEngine;

// Tilts the scale arm by how close the piece on it is to the current rat's order.
// Level = spot on; the further off, the steeper. Empty = money side down.
public class ScaleDisplay : MonoBehaviour
{
    [SerializeField] private Transform arm;
    [SerializeField] private Transform holder;

    [Tooltip("Local axis the arm tilts around. Flip its sign if the scale tips the wrong way.")]
    [SerializeField] private Vector3 tiltAxis = Vector3.forward;

    [SerializeField] private float maxTilt = 15f;
    [SerializeField] private float easeSpeed = 6f;

    private CheeseController cheese;
    private RoundManager round;
    private Quaternion armRest = Quaternion.identity;

    // -1 (empty or far too little) .. 0 (spot on) .. +1 (far too much).
    public float Balance { get; private set; } = -1f;

    public Transform Holder => holder != null ? holder : transform;

    private void Awake()
    {
        // Grady's fixed $1/$5/$10 poses no longer drive gameplay: the arm is driven here.
        foreach (Animator animator in GetComponentsInChildren<Animator>(true))
            animator.enabled = false;

        if (arm == null)
            arm = FindDeep(transform, "Arm");

        if (holder == null)
            holder = FindDeep(transform, "CheeseHolder");

        if (arm != null)
            armRest = arm.localRotation;
    }

    private void Update()
    {
        if (cheese == null)
            cheese = FindAnyObjectByType<CheeseController>();

        if (round == null)
            round = FindAnyObjectByType<RoundManager>();

        CheesePiece piece = cheese != null ? cheese.CurrentPiece : null;
        RatController rat = round != null ? round.GetCurrentRat() : null;

        Balance = CutMath.Balance(
            piece != null ? piece.Weight : 0f,
            rat != null && rat.order != null ? rat.order.requestedWeight : 0f);

        if (arm == null)
            return;

        Quaternion target = armRest * Quaternion.AngleAxis(Balance * maxTilt, tiltAxis);
        float t = 1f - Mathf.Exp(-easeSpeed * Time.deltaTime);
        arm.localRotation = Quaternion.Slerp(arm.localRotation, target, t);
    }

    private static Transform FindDeep(Transform parent, string name)
    {
        foreach (Transform child in parent.GetComponentsInChildren<Transform>(true))
        {
            if (child.name == name)
                return child;
        }

        return null;
    }
}
