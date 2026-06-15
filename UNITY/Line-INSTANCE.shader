Shader "Custom/Line-INSTANCE"
{
    Properties
    {
        _LineColor ("Line Color", Color) = (1.0, 0.6, 0.0, 1.0) // Neon Amber
        _LineRadius ("Line Radius", Range(0.01, 0.5)) = 0.04
    }
    SubShader
    {
        // Changed to Opaque to rule out alpha-sorting rendering bugs during testing
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }
        LOD 100

        Pass
        {
            Cull Back
            ZWrite On

            CGPROGRAM
            #pragma target 5.0
            
            #pragma vertex vert
            #pragma fragment frag
            #pragma multi_compile_instancing
     
            #include "UnityCG.cginc"

            struct appdata
            {
                float4 vertex : POSITION;   
                float3 normal : NORMAL;     
                float2 uv     : TEXCOORD0;  
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct v2f
            {
                float4 pos          : SV_POSITION;
                float3 localPos     : TEXCOORD0; 
                float3 cameraLocal  : TEXCOORD1; 
                float3 pA           : TEXCOORD3; 
                float3 pB           : TEXCOORD4; 
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            float4 _LineColor;
            float _LineRadius;

            float distanceToSegment(float3 p, float3 a, float3 b, out float t)
            {
                float3 ba = b - a;
                float3 pa = p - a;
                t = dot(pa, ba) / dot(ba, ba);
                t = clamp(t, 0.0, 1.0);
                return length(pa - ba * t);
            }

            v2f vert (appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_TRANSFER_INSTANCE_ID(v, o);

                o.localPos = v.vertex.xyz;

                // Reconstruct exact mathematical baseline tracking axis from vertex Y height
                o.pA = float3(-2.25f, v.vertex.y, 0.0f);
                o.pB = float3( 2.25f, v.vertex.y, 0.0f);

                // CRITICAL: Robust instance-aware Object space conversion for the camera position
                float4 worldCamera = float4(_WorldSpaceCameraPos, 1.0);
                o.cameraLocal = mul(unity_WorldToObject, worldCamera).xyz;

                o.pos = UnityObjectToClipPos(v.vertex);
                return o;
            }

            fixed4 frag (v2f i) : SV_Target
            {
                UNITY_SETUP_INSTANCE_ID(i);

                float3 ro = i.cameraLocal;
                float3 rd = normalize(i.localPos - i.cameraLocal); 

                // Algebraic Line-Cylinder intersection calculation
                float3 ba = i.pB - i.pA;
                float3 oa = ro - i.pA;

                float m = dot(ba, ba);
                float n = dot(ba, rd);
                float o = dot(ba, oa);
                float p = dot(oa, oa);
                float q = dot(oa, rd);

                float a = m - n * n;
                if (abs(a) < 0.00001) discard; // Avoid division by zero along grazing rays

                float b = m * q - n * o;
                float c = m * p - o * o - _LineRadius * _LineRadius * m;
                
                float h = b * b - a * c;
                if (h < 0.0) discard; // Missed the infinite container volume completely

                float tHit = (-b - sqrt(h)) / a;
                if (tHit < 0.0) discard; 

                float3 hitPos = ro + rd * tHit;

                // Clamp ray boundaries to line endpoints
                float segmentT;
                float dist = distanceToSegment(hitPos, i.pA, i.pB, segmentT);

                if (segmentT <= 0.0f || segmentT >= 1.0f)
                {
                    // Evaluate spherical end-caps analytical intersections
                    float3 capCenter = (segmentT <= 0.0f) ? i.pA : i.pB;
                    float3 oc = ro - capCenter;
                    float bCap = dot(oc, rd);
                    float cCap = dot(oc, oc) - _LineRadius * _LineRadius;
                    float hCap = bCap * bCap - cCap;
                    
                    if (hCap < 0.0) discard;
                    tHit = -bCap - sqrt(hCap);
                    if (tHit < 0.0) discard;
                    
                    hitPos = ro + rd * tHit;
                }

                // Return clean crisp solid coloring for analytical verification
                return _LineColor;
            }
            ENDCG
        }
    }
}