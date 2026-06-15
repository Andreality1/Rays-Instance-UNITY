Shader "Custom/MetaballCube"
{
    Properties
    {
        _Color ("Metaball Color", Color) = (0, 0.8, 1, 1)
        _Smoothness ("Blend Smoothness", Range(0.01, 0.5)) = 0.1
        _Threshold ("Metaball Size/Threshold", Range(0.1, 2.0)) = 1.0
    }
    SubShader
    {
        Tags { "RenderType"="Opaque" "Queue"="Geometry" }
        LOD 100

        Pass
        {
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            struct appdata
            {
                float4 vertex : POSITION;
            };

            struct v2f
            {
                float4 vertex : SV_POSITION;
                float3 localPos : TEXCOORD0;
                float3 viewDir : TEXCOORD1;
            };

            float4 _Color;
            float _Smoothness;
            float _Threshold;

            // Polynomial smooth minimum for blending metaballs smoothly
            float smin(float a, float b, float k)
            {
                float h = max(k - abs(a - b), 0.0) / k;
                return min(a, b) - h * h * h * k * (1.0 / 6.0);
            }

            // Signed Distance Function (SDF) for a Sphere
            float sdSphere(float3 p, float3 center, float radius)
            {
                return length(p - center) - radius;
            }

            // The Scene SDF combining multiple moving metaballs
            float map(float3 p)
            {
                // Animate ball positions over time inside local cube space (-0.5 to 0.5)
                float3 ball1 = float3(sin(_Time.y * 1.5) * 0.2, cos(_Time.y * 2.0) * 0.2, 0);
                float3 ball2 = float3(cos(_Time.y * 1.2) * 0.2, sin(_Time.y * 1.7) * 0.2, sin(_Time.y * 0.9) * 0.2);
                float3 ball3 = float3(0, sin(_Time.y * 2.5) * 0.15, cos(_Time.y * 1.1) * 0.2);

                // Define sphere distances
                float d1 = sdSphere(p, ball1, 0.15);
                float d2 = sdSphere(p, ball2, 0.12);
                float d3 = sdSphere(p, ball3, 0.14);

                // Smoothly blend them together
                float blend = smin(d1, d2, _Smoothness);
                blend = smin(blend, d3, _Smoothness);

                return blend;
            }

            // Calculate normals for lighting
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
                o.localPos = v.vertex.xyz; // Scale of default Unity cube is -0.5 to 0.5
                
                // Calculate camera position in object local space
                float3 objectSpaceCameraPos = mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1.0)).xyz;
                o.viewDir = normalize(o.localPos - objectSpaceCameraPos);
                
                return o;
            }

            fixed4 frag (v2f i) : SV_Target
            {
                float3 rayOrigin = i.localPos;
                float3 rayDir = normalize(i.viewDir);

                float t = 0.0;
                float maxDistance = 2.0; // Prevent infinite loops
                bool hit = false;
                float3 p = rayOrigin;

                // Raymarching loop inside the cube
                for (int step = 0; step < 64; step++)
                {
                    p = rayOrigin + rayDir * t;
                    
                    // If the ray leaves the boundaries of the local cube, stop tracking
                    if (any(abs(p) > 0.5)) {
                        t += 0.02; // Keep pushing ray forward to see if it re-enters or exits clip
                        continue;
                    }

                    float d = map(p);
                    
                    if (d < 0.001) // We hit a metaball surface!
                    {
                        hit = true;
                        break;
                    }
                    
                    t += d;
                    if (t > maxDistance) break;
                }

                if (hit)
                {
                    // Basic Lambertian directional lighting based on custom normals
                    float3 normal = getNormal(p);
                    float3 lightDir = normalize(float3(1, 1, -1));
                    float diffuse = max(0.3, dot(normal, lightDir)); // 0.3 ambient floor
                    
                    return _Color * diffuse;
                }

                // If no metaball is hit, discard the pixel so the cube is transparent
                discard;
                return 0;
            }
            ENDCG
        }
    }
}