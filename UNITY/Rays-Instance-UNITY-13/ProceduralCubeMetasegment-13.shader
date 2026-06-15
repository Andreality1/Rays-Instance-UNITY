// Upgrade NOTE: upgraded instancing buffer 'MetaballProps' to new syntax.

Shader "Custom/ProceduralCubeMetasegment-13"
{
    Properties
    {
        [Header(Metasegment Settings)]
        _Color ("Metasegment Color", Color) = (1, 0.6, 0, 1)
        _LineRadius ("Cylinder Radius", Range(0.01, 0.45)) = 0.15

        [Header(Wireframe Settings)]
        _WireColor ("Wireframe Color", Color) = (1, 1, 1, 1)
        _WireThickness ("Wireframe Thickness", Range(0.001, 0.1)) = 0.02
    }
   
    SubShader
    {
        Tags { "RenderType"="Transparent" "Queue"="Transparent" }
        LOD 100

        CGINCLUDE
        #include "UnityCG.cginc"

        UNITY_INSTANCING_BUFFER_START(MetaballProps)
            UNITY_DEFINE_INSTANCED_PROP(float4, _Color)
            UNITY_DEFINE_INSTANCED_PROP(float, _LineRadius)
            UNITY_DEFINE_INSTANCED_PROP(float4, _WireColor)
            UNITY_DEFINE_INSTANCED_PROP(float, _WireThickness)
        UNITY_INSTANCING_BUFFER_END(MetaballProps)
        ENDCG

        // ==========================================
        // PASS 1: RAYMARCHED HORIZONTAL CYLINDER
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
            #pragma multi_compile_instancing

            struct appdata
            {
                float4 vertex : POSITION;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct v2f
            {
                float4 vertex   : SV_POSITION;
                float3 localPos : TEXCOORD0; 
                float3 worldPos : TEXCOORD1;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            // Signed Distance Function for a flat-capped cylinder oriented along the X-axis
            float sdCylinderX(float3 p, float halfLength, float r)
            {
                // Radial component (distance from the X axis passing through Y and Z)
                float radialDist = length(p.yz) - r;
                
                // Axial component (distance from the center origin along the X axis)
                float axialDist = abs(p.x) - halfLength;
                
                // Combine internal and external distances seamlessly
                float externalDist = length(max(float2(axialDist, radialDist), 0.0));
                float internalDist = min(max(axialDist, radialDist), 0.0);
                
                return externalDist + internalDist;
            }

            float map(float3 p, float radius)
            {
                // Lock half-length to 0.45 so the flat caps stop exactly at the box boundary edge
                float halfLength = 0.45;
                return sdCylinderX(p, halfLength, radius);
            }

            float3 getNormal(float3 p, float radius)
            {
                float2 e = float2(0.001, 0.0);
                return normalize(float3(
                    map(p + e.xyy, radius) - map(p - e.xyy, radius),
                    map(p + e.yxy, radius) - map(p - e.yxy, radius),
                    map(p + e.yyx, radius) - map(p - e.yyx, radius)
                ));
            }

            v2f vert (appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_TRANSFER_INSTANCE_ID(v, o);
                
                o.vertex = UnityObjectToClipPos(v.vertex);
                o.localPos = v.vertex.xyz;
                o.worldPos = mul(unity_ObjectToWorld, v.vertex).xyz;
                return o;
            }

            fixed4 frag (v2f i) : SV_Target
            {
                UNITY_SETUP_INSTANCE_ID(i);

                // Un-skewed world space ray vector setup
                float3 worldRayDir = normalize(i.worldPos - _WorldSpaceCameraPos);
                float3 rayDir = normalize(mul((float3x3)unity_WorldToObject, worldRayDir));
                float3 rayOrigin = i.localPos;

                // Extract exact transform scales from the instance world matrix rows
                float scaleX = length(float3(unity_ObjectToWorld[0].x, unity_ObjectToWorld[1].x, unity_ObjectToWorld[2].x));
                float scaleY = length(float3(unity_ObjectToWorld[0].y, unity_ObjectToWorld[1].y, unity_ObjectToWorld[2].y));
                
                // Calculate scale-compensated radius to prevent the log from bloating when widened
                float configRadius = UNITY_ACCESS_INSTANCED_PROP(MetaballProps, _LineRadius);
                float adjustedRadius = configRadius * (scaleY / scaleX);

                float t = 0.0;
                float maxDistance = 5.0;
                bool hit = false;
                float3 p = rayOrigin;

                // Precision raymarching step execution loop
                for (int step = 0; step < 80; step++)
                {
                    p = rayOrigin + rayDir * t;
                    
                    // Strict local bounding cube boundary clip check
                    if (any(abs(p) > 0.501)) {
                        break;
                    }

                    float d = map(p, adjustedRadius);
                    if (d < 0.0005) 
                    {
                        hit = true;
                        break;
                    }
                    
                    t += d * 0.95;
                    if (t > maxDistance) break;
                }

                if (hit)
                {
                    float3 normal = getNormal(p, adjustedRadius);
                    
                    // Native object space lighting translation
                    float3 localLightDir = normalize(mul((float3x3)unity_WorldToObject, float3(0.5, 1.0, -0.4)));
                    float diffuse = max(0.2, dot(normal, localLightDir));
                    
                    float4 baseColor = UNITY_ACCESS_INSTANCED_PROP(MetaballProps, _Color);
                    return float4(baseColor.rgb * diffuse, baseColor.a);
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
            #pragma multi_compile_instancing

            struct appdata
            {
                float4 vertex : POSITION;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct v2g
            {
                float4 vertex : SV_POSITION;
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            struct g2f
            {
                float4 vertex : SV_POSITION;
                float3 barycentric : TEXCOORD0; 
                UNITY_VERTEX_INPUT_INSTANCE_ID
            };

            v2g vert(appdata v)
            {
                v2g o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_TRANSFER_INSTANCE_ID(v, o);
                o.vertex = UnityObjectToClipPos(v.vertex);
                return o;
            }

            [maxvertexcount(3)]
            void geom(triangle v2g input[3], inout TriangleStream<g2f> triStream)
            {
                g2f o;
                UNITY_SETUP_INSTANCE_ID(input[0]);

                for (int idx = 0; idx < 3; idx++)
                {
                    UNITY_TRANSFER_INSTANCE_ID(input[idx], o);
                    o.vertex = input[idx].vertex;
                    
                    if (idx == 0) o.barycentric = float3(1, 0, 0);
                    if (idx == 1) o.barycentric = float3(0, 1, 0);
                    if (idx == 2) o.barycentric = float3(0, 0, 1);
                    
                    triStream.Append(o);
                }
            }

            fixed4 frag(g2f i) : SV_Target
            {
                UNITY_SETUP_INSTANCE_ID(i);
                float minBary = min(min(i.barycentric.x, i.barycentric.y), i.barycentric.z);
                
                float configThickness = UNITY_ACCESS_INSTANCED_PROP(MetaballProps, _WireThickness);
                float wireAlpha = step(minBary, configThickness);
                if (wireAlpha < 0.001) discard;

                float4 targetWireColor = UNITY_ACCESS_INSTANCED_PROP(MetaballProps, _WireColor);
                return float4(targetWireColor.rgb, targetWireColor.a * wireAlpha);
            }
            ENDCG
        }
    }
}