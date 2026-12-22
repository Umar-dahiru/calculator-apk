using UnityEngine;

namespace CityDrive
{
    // Lightweight kinematic traffic cars travel around the four-sided city loop.
    public sealed class LoopTraffic : MonoBehaviour
    {
        public float speed = 10f;
        float distance;

        void Update()
        {
            distance = (distance + Time.deltaTime * speed) % 576f;
            int side = Mathf.FloorToInt(distance / 144f);
            float t = distance - side * 144f;
            Vector3 p, direction;
            switch (side)
            {
                case 0: p = new Vector3(-72 + t, .8f, 72); direction = Vector3.right; break;
                case 1: p = new Vector3(72, .8f, 72 - t); direction = Vector3.back; break;
                case 2: p = new Vector3(72 - t, .8f, -72); direction = Vector3.left; break;
                default: p = new Vector3(-72, .8f, -72 + t); direction = Vector3.forward; break;
            }
            transform.position = p;
            transform.rotation = Quaternion.LookRotation(direction);
        }
    }
}
