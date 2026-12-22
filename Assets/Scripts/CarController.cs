using UnityEngine;

namespace CityDrive
{
    [RequireComponent(typeof(Rigidbody))]
    public sealed class CarController : MonoBehaviour
    {
        [Header("Wheel colliders: front left, front right, rear left, rear right")]
        public WheelCollider[] wheels = new WheelCollider[4];
        public Transform[] wheelVisuals = new Transform[4];
        public Transform bodyVisual;
        public float maxMotorTorque = 1750f;
        public float maxBrakeTorque = 3600f;
        public float maxSteerAngle = 31f;
        public float maxSpeedKph = 145f;
        public float handbrakeTorque = 5200f;
        public bool automatic = true;
        public int gear = 1;
        public float SpeedKph { get; private set; }
        public float Rpm { get; private set; }
        public float Steering { get; private set; }
        public float LateralG { get; private set; }
        Rigidbody rb;
        Vector3 previousVelocity;

        void Awake()
        {
            rb = GetComponent<Rigidbody>();
            rb.mass = 1250f;
            rb.centerOfMass = new Vector3(0, -0.48f, 0.05f);
            rb.interpolation = RigidbodyInterpolation.Interpolate;
            rb.collisionDetectionMode = CollisionDetectionMode.ContinuousDynamic;
        }

        void FixedUpdate()
        {
            if (wheels == null || wheels.Length < 4) return;
            SpeedKph = rb.velocity.magnitude * 3.6f;
            LateralG = Vector3.Dot((rb.velocity - previousVelocity) / Mathf.Max(Time.fixedDeltaTime, .001f), transform.right) / 9.81f;
            previousVelocity = rb.velocity;
            float steerInput = DrivingInput.Steer;
            Steering = Mathf.MoveTowards(Steering, steerInput, Time.fixedDeltaTime * 4.8f);
            float speedFactor = Mathf.Lerp(1f, .48f, Mathf.Clamp01(SpeedKph / 150f));
            float steerAngle = Steering * maxSteerAngle * speedFactor;
            wheels[0].steerAngle = wheels[1].steerAngle = steerAngle;

            bool reverse = DrivingInput.Brake && SpeedKph < 2.5f;
            float torque = DrivingInput.Throttle ? maxMotorTorque : 0f;
            if (reverse) torque = -maxMotorTorque * .58f;
            if (!automatic) { float[] ratios = { 0f, .92f, .72f, .58f, .48f, .40f }; torque *= ratios[Mathf.Clamp(gear, 1, 5)]; }
            if (SpeedKph > maxSpeedKph && torque > 0) torque = 0;
            wheels[2].motorTorque = wheels[3].motorTorque = torque;

            float brake = DrivingInput.Brake && !reverse ? maxBrakeTorque : 0f;
            wheels[0].brakeTorque = wheels[1].brakeTorque = brake;
            wheels[2].brakeTorque = wheels[3].brakeTorque = DrivingInput.Handbrake ? handbrakeTorque : brake;
            var rearLeftFriction = wheels[2].sidewaysFriction;
            var rearRightFriction = wheels[3].sidewaysFriction;
            rearLeftFriction.stiffness = rearRightFriction.stiffness = DrivingInput.Handbrake ? .58f : 1.15f;
            wheels[2].sidewaysFriction = rearLeftFriction;
            wheels[3].sidewaysFriction = rearRightFriction;

            float wheelRpm = (Mathf.Abs(wheels[2].rpm) + Mathf.Abs(wheels[3].rpm)) * .5f;
            Rpm = Mathf.Clamp(850f + wheelRpm * 8.5f + (DrivingInput.Throttle ? 1100f : 0f), 800f, 7200f);
            if (automatic)
            {
                gear = SpeedKph < 1f && reverse ? -1 : SpeedKph < 1f ? 1 : Mathf.Clamp(1 + Mathf.FloorToInt(SpeedKph / 38f), 1, 5);
            }
            else gear = reverse ? -1 : Mathf.Clamp(gear, 1, 5);
            for (int i = 0; i < 4; i++)
                if (wheelVisuals != null && wheelVisuals.Length > i && wheelVisuals[i] && wheels[i])
                { wheels[i].GetWorldPose(out var p, out var q); wheelVisuals[i].SetPositionAndRotation(p, q * Quaternion.Euler(0, 0, 90)); }
            if (bodyVisual) bodyVisual.localRotation = Quaternion.Lerp(bodyVisual.localRotation, Quaternion.Euler(0, 0, -LateralG * 2.2f), Time.fixedDeltaTime * 3f);
        }

        public void ToggleTransmission() => automatic = !automatic;
        public void ShiftGear() { if (!automatic) gear = gear % 5 + 1; }
        public void ResetCar(Vector3 position, Quaternion rotation) { rb.velocity = Vector3.zero; rb.angularVelocity = Vector3.zero; transform.SetPositionAndRotation(position, rotation); }
        public System.Action Impact;
        void OnCollisionEnter(Collision collision) { if (collision.relativeVelocity.magnitude > 3.5f) Impact?.Invoke(); }
        public Rigidbody Body => rb;
    }
}
