Shader "Custom/ProceduralCubeMetaball"
{
    Properties
    {
        _Color ("Metaball Color", Color) = (0, 0.8, 1, 1)
        _Smoothness ("Blend Smoothness", Range(0.01, 0.5)) = 0.15
        _BallRadius ("Base Ball Radius", Range(0.01, 0.4)) = 0.15
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }
        LOD 100

        Pass
        {
            Cull Off // CRITICAL: Prevents invisible faces when viewing close-up or from behind
            
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            struct appdata
            {
                float4 vertex : POSITION; // Receives coordinates passed straight from C# vertex array
            };

            struct v2f
            {
                float4 vertex   : SV_POSITION;
                float3 localPos : TEXCOORD0; // Direct interpolation of custom vertex positions
                float3 viewDir  : TEXCOORD1; // Object space direction of the ray
            };

            float4 _Color;
            float _Smoothness;
            float _BallRadius;

            // Polynomial smooth minimum for fluid metaball blending
            float smin(float a, float b, float k)
            {
                float h = max(k - abs(a - b), 0.0) / k;
                return min(a, b) - h * h * h * k * (1.0 / 6.0);
            }

            // Signed Distance Function for a sphere
            float sdSphere(float3 p, float3 center, float radius)
            {
                return length(p - center) - radius;
            }

            // Scene calculation mapping metaballs strictly bounded inside local space
            float map(float3 p)
            {
                // Smoothly animate centers within our explicit (-0.5 to 0.5) custom mesh array boundaries
                float3 ball1 = float3(sin(_Time.y * 1.6) * 0.2, cos(_Time.y * 1.9) * 0.2, 0.0);
                float3 ball2 = float3(cos(_Time.y * 1.3) * 0.2, sin(_Time.y * 1.5) * 0.2, sin(_Time.y * 1.1) * 0.2);
                float3 ball3 = float3(0.0, sin(_Time.y * 2.2) * 0.15, cos(_Time.y * 1.4) * 0.2);

                float d1 = sdSphere(p, ball1, _BallRadius);
                float d2 = sdSphere(p, ball2, _BallRadius * 0.85);
                float d3 = sdSphere(p, ball3, _BallRadius * 1.15);

                float blend = smin(d1, d2, _Smoothness);
                blend = smin(blend, d3, _Smoothness);

                return blend;
            }

            // Normals generation using local space coordinate sampling derivatives
            float3 getNormal(float3 p)
            {
                float2 e = float2(0.001, 0.0);
                return normalize(float3(
                    map(p + e.xyy) - map(p - e.xyy),
                    map(p + e.yxy) - map(p - e.yxy),
                    map(p + e.yyx) - map(p - e.yyx)
                ));
            }

            v2f vert (appdata v)
            {
                v2f o;
                o.vertex = UnityObjectToClipPos(v.vertex);
                
                // Directly bind structural raw vertex coordinates to go downstream to fragment stage
                o.localPos = v.vertex.xyz; 
                
                // Translate the camera position directly into object space coordinates
                float3 objectSpaceCameraPos = mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1.0)).xyz;
                o.viewDir = o.localPos - objectSpaceCameraPos; // Leave un-normalized to keep proper ray scale
                
                return o;
            }

            fixed4 frag (v2f i) : SV_Target
            {
                // Setup the ray using structural raw coordinates
                float3 rayOrigin = i.localPos;
                float3 rayDir = normalize(i.viewDir);

                float t = 0.0;
                float maxDistance = 3.0; 
                bool hit = false;
                float3 p = rayOrigin;

                // Raymarch execution inside the custom vertex grid space
                for (int step = 0; step < 64; step++)
                {
                    p = rayOrigin + rayDir * t;
                    
                    // Stop marching if the ray drifts away from the explicit boundary edges (-0.5 to 0.5)
                    if (any(abs(p) > 0.51)) {
                        break;
                    }

                    float d = map(p);
                    
                    if (d < 0.001) // Mathematical collision discovered
                    {
                        hit = true;
                        break;
                    }
                    
                    // Always advance safely forward based on distance field thickness
                    t += max(d, 0.005); 
                    if (t > maxDistance) break;
                }

                if (hit)
                {
                    float3 normal = getNormal(p);
                    float3 lightDir = normalize(float3(0.5, 1.0, -0.4));
                    float diffuse = max(0.2, dot(normal, lightDir));
                    
                    return _Color * diffuse;
                }

                // Discard pixels where the ray passes entirely through the bounds without a hit
                discard;
                return 0;
            }
            ENDCG
        }
    }
}