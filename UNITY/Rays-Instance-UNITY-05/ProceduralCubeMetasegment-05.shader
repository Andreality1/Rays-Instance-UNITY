Shader "Custom/ProceduralCubeMetasegment-05"

{
    Properties
    {
        [Header(Metasegment Settings)]
        _Color ("Metasegment Color", Color) = (1, 0.6, 0, 1) // Neon Amber
        _LineRadius ("Segment Radius", Range(0.01, 0.4)) = 0.12

        [Header(Wireframe Settings)]
        _WireColor ("Wireframe Color", Color) = (1, 1, 1, 1) // Solid White
        _WireThickness ("Wireframe Thickness", Range(0.001, 0.1)) = 0.02
    }
    SubShader
    {
        Tags { "RenderType"="Transparent" "Queue"="Transparent" }
        LOD 100

        // ==========================================
        // PASS 1: RAYMARCHED METASEGMENT CAPSULE
        // ==========================================
        Pass
        {
            Blend SrcAlpha OneMinusSrcAlpha
            Cull Off 
            ZWrite On
            
            CGPROGRAM
            #pragma target 4.0
            #pragma vertex vert
            #pragma fragment frag
            #include "UnityCG.cginc"

            struct appdata
            {
                float4 vertex : POSITION; 
            };

            struct v2f
            {
                float4 vertex   : SV_POSITION;
                float3 localPos : TEXCOORD0; 
                float3 viewDir  : TEXCOORD1; 
            };

            float4 _Color;
            float _LineRadius;

            float sdCapsule(float3 p, float3 a, float3 b, float r)
            {
                float3 pa = p - a, ba = b - a;
                float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
                return length(pa - ba * h) - r;
            }

            float map(float3 p)
            {
                float3 pA = float3(-0.35, 0.0, 0.0);
                float3 pB = float3( 0.35, 0.0, 0.0);

                pA.y += sin(_Time.y * 2.0) * 0.15;
                pA.z += cos(_Time.y * 1.5) * 0.15;

                pB.y += cos(_Time.y * 2.3) * 0.15;
                pB.z += sin(_Time.y * 1.8) * 0.15;

                return sdCapsule(p, pA, pB, _LineRadius);
            }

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
                o.localPos = v.vertex.xyz;
                
                float3 objectSpaceCameraPos = mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1.0)).xyz;
                o.viewDir = o.localPos - objectSpaceCameraPos;
                
                return o;
            }

            fixed4 frag (v2f i) : SV_Target
            {
                float3 rayOrigin = i.localPos;
                float3 rayDir = normalize(i.viewDir);

                float t = 0.0;
                float maxDistance = 3.0;
                bool hit = false;
                float3 p = rayOrigin;

                for (int step = 0; step < 64; step++)
                {
                    p = rayOrigin + rayDir * t;
                    
                    if (any(abs(p) > 0.51)) {
                        break;
                    }

                    float d = map(p);
                    
                    if (d < 0.001) 
                    {
                        hit = true;
                        break;
                    }
                    
                    t += max(d, 0.005);
                    if (t > maxDistance) break;
                }

                if (hit)
                {
                    float3 normal = getNormal(p);
                    float3 lightDir = normalize(float3(0.5, 1.0, -0.4));
                    float diffuse = max(0.2, dot(normal, lightDir));
                    
                    return float4(_Color.rgb * diffuse, _Color.a);
                }

                discard;
                return 0;
            }
            ENDCG
        }

        // ==========================================
        // PASS 2: PROCEDURAL TRIANGLE WIREFRAME GRID
        // ==========================================
        Pass
        {
            Blend SrcAlpha OneMinusSrcAlpha
            ZWrite Off
            Cull Off
            ZTest Always 

            CGPROGRAM
            #pragma target 4.0 
            #pragma vertex vert
            #pragma geometry geom
            #pragma fragment frag
            #include "UnityCG.cginc"

            struct appdata
            {
                float4 vertex : POSITION;
            };

            struct v2g
            {
                float4 vertex : SV_POSITION;
            };

            struct g2f
            {
                float4 vertex : SV_POSITION;
                float3 barycentric : TEXCOORD0; 
            };

            float4 _WireColor;
            float _WireThickness;

            v2g vert(appdata v)
            {
                v2g o;
                o.vertex = UnityObjectToClipPos(v.vertex);
                return o;
            }

            [maxvertexcount(3)]
            void geom(triangle v2g input[3], inout TriangleStream<g2f> triStream)
            {
                g2f o;

                o.vertex = input[0].vertex;
                o.barycentric = float3(1, 0, 0);
                triStream.Append(o);

                o.vertex = input[1].vertex;
                o.barycentric = float3(0, 1, 0);
                triStream.Append(o);

                o.vertex = input[2].vertex;
                o.barycentric = float3(0, 0, 1);
                triStream.Append(o);
            }

            fixed4 frag(g2f i) : SV_Target
            {
                float minBary = min(min(i.barycentric.x, i.barycentric.y), i.barycentric.z);
                float wireAlpha = step(minBary, _WireThickness);

                if (wireAlpha < 0.001) discard;

                return float4(_WireColor.rgb, _WireColor.a * wireAlpha);
            }
            ENDCG
        }
    }
}