using UnityEngine;

// A piece of cheese cut from a wheel. Holds what it is and how big it is; shows nothing.
public class CheesePiece : MonoBehaviour
{
    public CheeseProfileSO Profile { get; private set; }
    public int Slices { get; private set; }

    public float Weight => Profile != null ? Slices * Profile.weightPerSlice : 0f;

    public void Init(CheeseProfileSO profile, int slices)
    {
        Profile = profile;
        Slices = slices;
    }
}
