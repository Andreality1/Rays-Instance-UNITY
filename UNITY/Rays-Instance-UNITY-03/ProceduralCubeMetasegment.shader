Shader "Custom/ProceduralCubeMetasegment"
{
    Properties
    {
        _Color ("Metasegment Color", Color) = (1, 0.6, 0, 1) // Neon Amber
        _LineRadius ("Segment Radius", Range(0.01, 0.4)) = 0.12
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }
        LOD 100

        Pass
        {
            Cull Off // Keeps volume rendering visible from all viewing angles
            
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
            float _LineRadius;

            // Signed Distance Function for a 3D Capsule / Line Segment
            float sdCapsule(float3 p, float3 a, float3 b, float r)
            {
                float3 pa = p - a, ba = b - a;
                float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
                return length(pa - ba * h) - r;
            }

            // Scene calculation mapping a metasegment inside local custom mesh boundaries
            float map(float3 p)
            {
                // Define two endpoints (A and B) within our explicit (-0.5 to 0.5) custom mesh bounds.
                // We stretch the line horizontally along the local X-axis.
                float3 pA = float3(-0.35, 0.0, 0.0);
                float3 pB = float3( 0.35, 0.0, 0.0);

                // Animate the endpoints dynamically over time so the metasegment twists/deforms fluidly
                pA.y += sin(_Time.y * 2.0) * 0.15;
                pA.z += cos(_Time.y * 1.5) * 0.15;

                pB.y += cos(_Time.y * 2.3) * 0.15;
                pB.z += sin(_Time.y * 1.8) * 0.15;

                // Calculate the distance to this animated line segment with a custom width/radius
                float d = sdCapsule(p, pA, pB, _LineRadius);

                return d;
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
                o.viewDir = o.localPos - objectSpaceCameraPos; // Un-normalized to preserve proper ray scale
                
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
                    
                    if (d < 0.001) // Metasegment capsule surface hit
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
                    float diffuse = max(0.2, dot(normal, lightDir)); // 0.2 ambient base floor
                    
                    return _Color * diffuse;
                }

                // Discard pixels where the ray passes entirely through the bounds without hitting the capsule
                discard;
                return 0;
            }
            ENDCG
        }
    }
}